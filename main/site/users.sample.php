<?php
// users.sample.php - the dev seed accounts (passwords in README.txt). dev/mac/setup.sh copies it to users.php (not in git).
return [
    'superadmin' => ['pass'=>'$2y$10$A1TRypsNZdunF4xUgraHSeEWcCU1H7v8BuC8sa4Vw7T15MJa3Vf9y', 'role'=>'superadmin', 'label'=>'Super Admin', 'filter'=>null],
    'cz_manager' => ['pass'=>'$2y$10$qxG59uVPjWlXyfWIwrRRXe180ZVe6uJ8N337hYivyAI8OzEOe.RAC', 'role'=>'zone', 'label'=>'Central Zone Mgr', 'filter'=>['zone'=>'Central Zone']],
    'rohan_c1' => ['pass'=>'$2y$10$zIF3Ejj.ztSvWxD3m9uEze.amHG1phTbvzB.wb1ZZs.O7UbGWs7.i', 'role'=>'zone', 'label'=>'Rohan Central 1', 'filter'=>['zone'=>'Central Zone'], 'org'=>'rohan'],
    'rohan_c2' => ['pass'=>'$2y$10$9MhSZn4lBDXZ7cJ0WI5WmuMPiZlbNERtCquRjbCEjlumH6MBhgaLC', 'role'=>'zone', 'label'=>'Rohan Central 2', 'filter'=>['zone'=>'Central Zone'], 'org'=>'rohan'],
    'hpcl_c1' => ['pass'=>'$2y$10$kUYx0BpcgWo6lWX4dEnpkOcLW1YUG9m69mMXdczaBPNuodN1D72z6', 'role'=>'zone', 'label'=>'HPCL Central 1', 'filter'=>['zone'=>'Central Zone'], 'org'=>'hpcl'],
    'hpcl_c2' => ['pass'=>'$2y$10$nlgkP5lGSndz7BHYzftfh.K8Tjta36KwWypA6/rNeGft6.MB5X016', 'role'=>'zone', 'label'=>'HPCL Central 2', 'filter'=>['zone'=>'Central Zone'], 'org'=>'hpcl'],
    'hpcl_e1' => ['pass'=>'$2y$10$rvBK22roP19Axhrt73TbFun5XceFzu9SIA5.CSBbtXnQo14ezB4.a', 'role'=>'zone', 'label'=>'HPCL East 1', 'filter'=>['zone'=>'East Central Zone'], 'org'=>'hpcl'],
    'rohan_e1' => ['pass'=>'$2y$10$lGfBseW5OMfzelrQpaEpY.rtkMUup8uzMnX8r2tFWLxZxPMkxQFLi', 'role'=>'zone', 'label'=>'Rohan East 1', 'filter'=>['zone'=>'East Central Zone'], 'org'=>'rohan'],
    'rohan_n1' => ['pass'=>'$2y$10$A.vSVv4OV4uKZ5fGPK.cTugNAu.hal4dCCL1V8qud3dlQgcmpMIry', 'role'=>'zone', 'label'=>'Rohan North 1 (no HPCL officer)', 'filter'=>['zone'=>'North Central Retail'], 'org'=>'rohan'],
];
