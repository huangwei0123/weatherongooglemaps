 load "./tileshelp.ncl"
 load "./plot_a_tile.ncl"
 load "./plot_a_domain.ncl"

 flnm = "/Users/weihuang/data/gfs.t12z.pgrb2.0p50.f012.grib2"
 f = addfile(flnm, "r")
;print(f)

 zoomLevel = 6
 tilesize = toint(2^zoomLevel)
 nsPoint = new((/tilesize + 1/), float)
 wePoint = new((/tilesize + 1/), float)

 xStart = tilesize/2
 do yStart = 0, tilesize - 1
    NWPoint=tile2latlon(zoomLevel,xStart,yStart,0)
    nsPoint(yStart) = tofloat(NWPoint(0))
 end do

 yStart = tilesize/2
 do xStart = 0, tilesize - 1
    NWPoint=tile2latlon(zoomLevel,xStart,yStart,0)
    wePoint(xStart) = tofloat(NWPoint(1))
 end do

 nsPoint(tilesize) = -nsPoint(0)
 wePoint(tilesize) = -wePoint(0)

;print("nsPoint = " + nsPoint)
;print("wePoint = " + wePoint)

 xStart = 36
 yStart = 18
 outDir = "."

;lon = f->lon_0
;lat = f->lat_0
;lev = f->lv_ISBL0
;print(lev)

 slp = f->PRMSL_P0_L101_GLL0
 slp = 0.01 * slp

 res = get_base_res(True)
 set_cn_line_res(res, 900.0, 1080.0)
 set_cn_line_res4zoom(res, zoomLevel)

 plot_a_tile(slp, res, zoomLevel, 6, \
             xStart, yStart, \
             wePoint, nsPoint, outDir, True)

;plot_a_domain(slp, zoomLevel, res, outDir, True)

