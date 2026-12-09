;--------------------------------------------------------
;Compute view-port based on pixels
undef("reset_viewport")
procedure reset_viewport(x_pixel:integer, y_pixel:integer, \
                         res:logical)
local xp, yp, xb, yb
begin
   xp = toint(0.5*((20.0*x_pixel)/9.0 + 1.0))
   yp = toint(0.5*((20.0*y_pixel)/9.0 + 1.0))
   xb = 0.5*(xp - x_pixel)
   yb = 0.5*(yp - y_pixel)

  ;print("x_pixel = " + x_pixel + ", xp = " + xp + ", xb = " + xb)
  ;print("y_pixel = " + y_pixel + ", yp = " + yp + ", yb = " + yb)

   res@vpXF      = xb / xp
   res@vpYF      = 1.0 - yb / yp
   res@vpWidthF  = 1.0 - 2.0 * res@vpXF
   res@vpHeightF = res@vpYF - yb / yp

  ;print(res)
end

;--------------------------------------------------------
;define workstation
undef("get_wks")
function get_wks(x_pixel:integer, y_pixel:integer, \
                 type:string, out_flnm:string)
local cmap
begin
  ;Define a color map for weather symbols
   cmap = (/(/ 0., 0., 0. /),    \  ; 0 - White background.
            (/ 1., 1., 1. /),    \  ; 1 - Black foreground.
            (/ 1., 0., 0. /),    \  ; 2 - Red.
            (/ 0., 0., 1. /),    \  ; 3 - Blue.
            (/ 0., 1., 1. /),    \  ; 4 - Cyan.
            (/ 1., 0., 1. /),    \  ; 5 - Magenta.
            (/ 1., 1., 0. /),    \  ; 6 - yellow.
            (/ 0., 1., 0. /)     \  ; 7 - green.
           /)

   wks_type = type

  ;if(type .eq. "png") then
      wks_type@wkWidth = toint(0.5*((x_pixel * 20.) /9. + 1))
      wks_type@wkHeight = toint(0.5*((y_pixel * 20.) / 9. + 1))
      wks_type@wkBackgroundOpacityF = 0.0
     ;print(wks_type)
  ;end if

   wks = gsn_open_wks(wks_type, out_flnm)

   gsn_define_colormap(wks, cmap)

   return wks
end

undef("get_resource")
function get_resource(debugOn:logical)
begin
   res                      = True
   res@gsnMaximize          = False
  ;res@gsnMaximize          = True
   res@vpClipOn             = True
   res@vpKeepAspect         = True

   res@gsnDraw              = False
   res@gsnFrame             = False

  ;Define size of map in frame.
  ;if(debugOn) then
      res@vpXF              = 0.05
      res@vpYF              = 0.95
      res@vpWidthF          = 0.90
      res@vpHeightF         = 0.90
  ;else
  ;   res@vpXF              = 0.0
  ;   res@vpYF              = 1.0
  ;   res@vpWidthF          = 1.0
  ;   res@vpHeightF         = 1.0
  ;end if

   res@tmYRBorderOn     = False                    ; turn off right border
   res@tmYROn           = False                    ; no YR tick marks

   res@tmXTBorderOn     = False                    ; turn off top border
   res@tmXTOn           = False                    ; no XT tick marks

   res@tmYLBorderOn     = False
   res@tmYLOn           = False

   res@tmXBBorderOn     = False
   res@tmXBOn           = False

   return res
end

;Create map.
undef("get_map")
function get_map(wks, res:logical, debugOn:logical)
local map_projection
begin
  ;map_projection = "Mercator"
   map_projection = "CylindricalEquidistant"

  ;Set some map resources.
   res@mpProjection      = map_projection   ; choose projection
   res@mpGridAndLimbOn   = debugOn          ; turn on lat/lon lines
   res@mpPerimOn         = debugOn          ; turn off box around plot
   res@mpOutlineOn       = debugOn
  ;res@mpOutlineOn       = True

   res@mpLimitMode       = "LatLon"
   res@mpMinLatF         =  -90.0
   res@mpMaxLatF         =   90.0
   res@mpMinLonF         = -180.0
   res@mpMaxLonF         =  180.0

   if(debugOn) then
      res@mpFillDrawOrder        = "PreDraw"

      res@mpOutlineBoundarySets  = "National"
      res@mpNationalLineColor    = 1
      res@mpGridAndLimbOn        = True

      res@mpLandFillColor        = "Tan"
      res@mpOceanFillColor       = "RoyalBlue1"
      res@mpInlandWaterFillColor = "PaleTurquoise3"

      res@mpFillOn               = True
   else
      res@mpFillOn               = False
   end if

  ;res@mpFillDrawOrder	      = "PreDraw"
  ;res@tfPolyDrawOrder        = "PreDraw"
  ;res@mpLabelDrawOrder	      = "PreDraw"
  ;res@mpPerimDrawOrder       = "PreDraw"
  ;res@mpOutlineDrawOrder     = "PreDraw"
  ;res@mpGridAndLimbDrawOrder = "PreDraw"

   res@mpGreatCircleLinesOn   = True

  ;map = gsn_map(wks, map_projection, res)
   map = gsn_csm_map(wks, res)

   wmsetp("ezf", 1)           ; Tell wmap we are using an existing map projection.

   return map
end

;px = 1024
;py = 1024

;res = True

;reset_viewport(px, py, res)
