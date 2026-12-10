 load "./tileshelp.ncl"
;load "./plot_wind_temp_on_tile.ncl"
 load "./plot_wind_temp_on_domain.ncl"

 flnm = "/Users/weihuang/data/gfs.t12z.pgrb2.0p50.f012.grib2"
 f = addfile(flnm, "r")
;print(f)

 zoomLevel = 0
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

 xStart = tilesize/2
 yStart = tilesize/2
 outDir = "."

 lon = f->lon_0
 lat = f->lat_0
 lev = f->lv_ISBL0
;print(lev)

 uu = f->UGRD_P0_L100_GLL0(20, :, :)
 vv = f->VGRD_P0_L100_GLL0(20, :, :)
 tt = f->TMP_P0_L100_GLL0(20, :, :)
 tt = tt - 273.0

;plot_wind_temp_on_tile(zoomLevel, lon, lat, \
;                       uu, vv, tt, xStart, yStart, \
;                       wePoint, nsPoint, outDir)

 plot_wind_temp_on_domain(zoomLevel, lon, lat, \
                          uu, vv, tt, outDir, True)

