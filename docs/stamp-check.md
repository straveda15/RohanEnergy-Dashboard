# Stamp and signature check (mobile app)

When a Proof of Delivery is uploaded from the app (payment receipts are not checked), the server shows the picture to an AI vision model and tells the
uploader whether it finds a stamp and a signature. It only warns: the user can retake or upload anyway. The web portal does the same (see below).

## Turn it on
1. Sign up at https://console.groq.com and create a key under API Keys. Never put the key in the app, in git or in a chat.
2. In the Groq console, Settings > Data Controls, turn on Zero Data Retention (otherwise Groq may keep request logs up to 30 days).
3. In the server's `config.php` add: `define('GROQ_API_KEY', 'your key');`
4. Upload `app.php` and `app-doccheck.php`.

## Model and limits
- Default model: `qwen/qwen3.8-27b`. Groq retires models often; when it does, add `define('GROQ_VISION_MODEL', '...');` to `config.php`.
- The free plan is small. Measured on 28 Dec 2026: 100 requests and 200,000 tokens a day, 8,000 tokens a minute. One check is about
  1,500 to 2,600 tokens and Groq also counts the 800 reserved for the answer, so expect roughly 60 to 90 checks a day. The allowance refills gradually.
  A check is one request, two for a two-page PDF with something missing. Over the limit, uploads go on unchecked and the app says so.

## What is checked
Photos, and the first two pages of a PDF (drawn on the phone). Excel, Word and CSV files are not checked. Only the receiver's marks count, not
Rohan Energy's "Authorised Signatory". Any words the receiver writes by hand count as the signature (a name, "received", OK, in any
script), because the model cannot tell those from a signature; numbers alone do not. The answer is an AI's reading and can be wrong.

## Web portal (added 28 Dec 2026)
The portal runs the same check when a Proof of Delivery is chosen on an order (`orders.js` docCheck, `orders.php?action=doc_check`,
signed-in Super Admin / Rohan Energy officers only, CSRF checked). PDFs are drawn in the browser with pdf.js 4.10.38 from cdnjs.
The same change made JPG and PNG acceptable as a Proof of Delivery (`ORD_POD_EXT`).
