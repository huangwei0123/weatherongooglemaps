 load "./tileshelp.ncl"
 load "./res.ncl"
 load "./utils.ncl"
 load "./plot_a_domain.ncl"

 flnm = "/Users/weihuang/data/gfs.t12z.pgrb2.0p50.f012.grib2"
 f = addfile(flnm, "r")
;print(f)

 trn = f->APCP_P8_L1_GLL0_acc6h

;Original precipitation has units kg/m-2.
;We need to convert it inches:
 factor = 0.0393701
 trn = factor * trn
 trn@units = "inch"

;res = get_base_res(True)
 res = get_base_res(False)

 rgbs = (/ (/255, 255, 255,   0/), \
           (/  0, 139,   0, 128/), \
           (/  0, 205,   0, 196/), \
           (/  0, 238,   0, 255/), \
           (/  0, 255,   0, 255/), \
           (/255, 255,   0, 255/), \
           (/205, 205,   0, 255/), \
           (/255, 165,   0, 255/), \
           (/255, 127,   0, 255/), \
           (/255,  48,  48, 255/), \
           (/205,  38,  38, 255/), \
           (/139,  26,  26, 255/), \
           (/255,   0, 255, 255/), \
           (/205,   0, 205, 255/), \
           (/139,   0, 139, 255/), \
           (/238,  64,   0, 255/), \
           (/128,  32,   0, 255/) /)
 colors = rgbs/255.
 levels = (/0.01, 0.05, 0.10, 0.5, 1.0, 1.5, 2.0, 2.50, \
            3.00, 3.50, 4.00, 5.0, 6.0, 7.0, 8.0, 16.0/)

 set_cn_fill_res(res, levels, colors)

 outDir = "./images"
 do zoomLevel = 0, 6
    plot_a_domain(trn, zoomLevel, res, outDir, False)
 end do

