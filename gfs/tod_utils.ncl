;-----------------------------------------------------------------------
; convert a tilexy coord to lat/lon
; in google maps - tx is left-to -right 
;                  ty is top-to-bottom  
;-----------------------------------------------------------------------
undef("tile2latlon")
function tile2latlon(zoom:integer, tx:integer, ty:integer)
local pi,z2,n,lat,lon
begin
   pi = 4.0d*atan(1.0d)

   z2=2.0d^zoom
   if(zoom.ge.1) then
      z1=2.0d^(zoom-1)
   else 
      z1=1.0d
   end if

  ;use -180/180 range
   lon=180.0d*(tx/z1-1)

   n=pi*(1.0- 2.0*ty / z2)

   lat=180.0/pi * atan( 0.5*( exp(n)-exp(-n)))

   pos=(/lat,lon/)

   return pos
end

;-----------------------------------------------------------------------
; ty& zoom get a valid lon 
;-----------------------------------------------------------------------
undef("tile2lat")
function tile2lat(ty:numeric, zoom:numeric)
local n,pi,z2
begin
   z2 = 2.0d^zoom
   pi = 4.0d*atan(1.0d)
   n  = pi*(1.0d- 2.0d*ty / z2 )

   lat = 180.0d/pi * atan(0.5d*(exp(n)-exp(-n)))

   return lat
end   

;-----------------------------------------------------------------------
; ty& zoom get a valid lon
;-----------------------------------------------------------------------
undef("set_tile_points")
procedure set_tile_points(baseZoomLevel:integer, opt:logical)
local tilesize, ctx, cty, xStart, yStart, nsPoint, wePoint
begin
   tilesize = toint(2^baseZoomLevel)

   ctx = tilesize/2
   cty = tilesize/2

   nsPoint = new((/tilesize + 1/), float)
   wePoint = new((/tilesize + 1/), float)

   xStart = tilesize/2
   do yStart = 0, tilesize - 1
      NWPoint=tile2latlon(baseZoomLevel,xStart,yStart)
      nsPoint(yStart) = tofloat(NWPoint(0))
   end do

   yStart = tilesize/2
   do xStart = 0, tilesize - 1
      NWPoint=tile2latlon(baseZoomLevel,xStart,yStart)
      wePoint(xStart) = tofloat(NWPoint(1))
   end do

   nsPoint(tilesize) = -nsPoint(0)
   wePoint(tilesize) = -wePoint(0)

  ;print("nsPoint = " + nsPoint)
  ;print("wePoint = " + wePoint)

   opt@nsPoint = nsPoint
   opt@wePoint = wePoint

   delete([/tilesize, ctx, cty, xStart, yStart/])
end

