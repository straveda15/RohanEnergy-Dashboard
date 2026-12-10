// webrun: runs the real web portal in WebKit (Safari's engine) and drives it with a test script, so the server's copies of the web's browser code can be
// compared with the web itself (macOS only, dev portal only).
// usage: webrun <base-url> <username> <password> <org> <test.js> <args.json> <out.json> [timeout-seconds]
//   test.js defines `async function main(args)`; its return value is written to out.json as JSON.
import AppKit
import WebKit

let a = CommandLine.arguments
guard a.count >= 8 else { FileHandle.standardError.write("usage: webrun base user pass org test.js args.json out.json [timeout]\n".data(using: .utf8)!); exit(2) }
let base = a[1], user = a[2], pass = a[3], org = a[4]
let test = try! String(contentsOfFile: a[5], encoding: .utf8)
let argsJSON = try! String(contentsOfFile: a[6], encoding: .utf8)
let outPath = a[7]
let limit = a.count > 8 ? Double(a[8]) ?? 600 : 600

final class Runner: NSObject, WKNavigationDelegate {
  let web: WKWebView
  var step = 0
  override init() {
    let cfg = WKWebViewConfiguration()
    cfg.websiteDataStore = .nonPersistent()
    web = WKWebView(frame: .init(x: 0, y: 0, width: 1400, height: 1000), configuration: cfg)
    super.init()
    web.navigationDelegate = self
  }
  func start() { web.load(URLRequest(url: URL(string: base + "index.html")!)) }
  func fail(_ m: String) { FileHandle.standardError.write((m + "\n").data(using: .utf8)!); exit(1) }
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
    step += 1
    if step == 1 {
      let js = "const r = await fetch('auth.php', {method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify({action: 'login', username: u, password: p, org: o})}); return await r.text();"
      w.callAsyncJavaScript(js, arguments: ["u": user, "p": pass, "o": org], in: nil, in: .page) { r in
        switch r {
        case .success(let v): if !"\(v)".contains("\"ok\":true") { self.fail("login failed: \(v)") }; w.reload()
        case .failure(let e): self.fail("login: \(e)")
        }
      }
    } else if step == 2 {
      let js = """
        const t0 = Date.now();
        while (!((window.OM && OM.kind && document.getElementById('om-overlay')) || (typeof currentUser !== 'undefined' && currentUser && currentUser.role === 'entry')))   /* a Data Entry account has no order module */ { if (Date.now() - t0 > 20000) throw new Error('the order module did not start'); await new Promise(r => setTimeout(r, 50)); }
        await new Promise(r => setTimeout(r, 400));
        \(test)
        return JSON.stringify(await main(JSON.parse(argsJSON)));
        """
      w.callAsyncJavaScript(js, arguments: ["argsJSON": argsJSON], in: nil, in: .page) { r in
        switch r {
        case .success(let v):
          try! "\(v)".write(toFile: outPath, atomically: true, encoding: .utf8); exit(0)
        case .failure(let e): self.fail("test: \(e)")
        }
      }
    }
  }
}
let app = NSApplication.shared
let r = Runner()
r.start()
DispatchQueue.main.asyncAfter(deadline: .now() + limit) { r.fail("timed out after \(limit) s") }
app.run()
