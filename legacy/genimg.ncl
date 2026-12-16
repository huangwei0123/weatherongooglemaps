 load "./tmp/tod/tileshelp.ncl"
 load "./tmp/tod/res.ncl"
 load "./tmp/tod/utils.ncl"
 load "./tmp/tod/plot_a_domain.ncl"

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

 res@mpMaxLonF = 0.0

 rgbs = (/ (/255, 255, 255,   0/), \
           (/  0, 139,   0,  32/), \
           (/  0, 205,   0,  64/), \
           (/  0, 238,   0,  96/), \
           (/  0, 255,   0, 128/), \
           (/  0, 255,   0, 160/), \
           (/255, 255,   0, 192/), \
           (/205, 205,   0, 224/), \
           (/255, 165,   0, 232/), \
           (/255, 127,   0, 240/), \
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

 if(.not. isdefined("debug")) then
    debug = False
 end if

 if(.not. isdefined("zoomLevel")) then
    zoomLevel = 2
 end if

 if(.not. isdefined("outDir")) then
    outDir = "/Users/weihuang/ge/images/west"
 end if

 trn = lonFlip(trn)
 do zoomLevel = 0, 6
    plot_a_domain(trn, zoomLevel, res, outDir, debug)
 end do

