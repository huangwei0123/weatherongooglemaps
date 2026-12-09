undef("get_wks")
function get_wks(pixelX:integer, pixelY:integer, type:string, outFile:string)
begin
  ;wks_type="png"
   wks_type = type
   wks_type@wkWidth = pixelX
   wks_type@wkHeight = pixelY
   wks_type@wkBackgroundOpacityF = 0.0
   wks = gsn_open_wks(wks_type, outFile)

   return wks
end

undef("get_base_res")
function get_base_res(debugOn:logical)
begin
   res                   = True
   res@mpFillOn          = False
   res@mpGridAndLimbOn   = False            ; turn on lat/lon lines
   res@mpPerimOn         = False            ; turn off box around plot
   res@mpProjection      = "Mercator"       ; choose projection
   res@mpOutlineOn       = debugOn

   if(debugOn) then
     ;res@mpFillDrawOrder        = "PreDraw"

     ;res@mpOutlineBoundarySets  = "National"
     ;res@mpNationalLineColor    = "Black"
     ;res@mpOutlineOn            = True
     ;res@mpGridAndLimbOn        = True

     ;res@mpLandFillColor        = "Tan"
     ;res@mpOceanFillColor       = "RoyalBlue1"
     ;res@mpInlandWaterFillColor = "PaleTurquoise3"

     ;res@mpFillOn               = True

     ;res@mpCenterLonF           = 180.0
      res@mpCenterLonF           = 0.0
   else
      res@mpOutlineOn            = True
     ;res@mpCenterLonF           = 180.0
      res@mpCenterLonF           = 0.0
   end if

   res@mpLimitMode       = "LatLon"
  ;res@mpMinLatF         =  -85.0
  ;res@mpMaxLatF         =   85.0
   res@mpMinLatF         =  -85.0511
   res@mpMaxLatF         =   85.0511
   res@mpMinLonF         = -180.0
   res@mpMaxLonF         =  180.0

   res@vpXF              = 0.0
   res@vpYF              = 1.0
   res@vpWidthF          = 1.0
   res@vpHeightF         = 1.0

  ;res@gsnAddCyclic      = False
  ;res@gsnDraw           = False                   ; do not draw the plot
  ;res@gsnFrame          = False

  ;res@vpKeepAspect      = False
  ;res@gsnMaximize       = True

  ;res@lbLabelBarOn      = False
   res@gsnLeftString     = ""
   res@gsnCenterString   = ""
   res@gsnRightString    = ""

   return res
end

undef("turn_map_on")
procedure turn_map_on(res:logical)
begin
   res@mpGridAndLimbOn = True             ; turn on lat/lon lines
   res@mpPerimOn       = True             ; turn off box around plot
   res@mpFillOn        = True
   res@mpOutlineOn     = True
end

;---------------------------------------------------------------------
;The original precip color
undef("get_precip_colors")
function get_precip_colors()
local rgbs
begin
  ;entry {value: 0.01 color {color_code: "0/139/0"}   label: "0.01\""}
  ;entry {value: 0.05 color {color_code: "0/205/0"}   label: "0.05\""}
  ;entry {value: 0.1  color {color_code: "0/238/0"}   label: "0.1\""}
  ;entry {value: 0.5  color {color_code: "0/255/0"}   label: "0.5\""}
  ;entry {value: 1.0  color {color_code: "255/255/0"} label: "1.0\""}
  ;entry {value: 1.5  color {color_code: "205/205/0"} label: "1.5\""}
  ;entry {value: 2.0  color {color_code: "255/165/0"} label: "2.0\""}
  ;entry {value: 2.5  color {color_code: "255/127/0"} label: "2.5\""}
  ;entry {value: 3.0  color {color_code: "255/48/48"} label: "3.0\""}
  ;entry {value: 3.5  color {color_code: "205/38/38"} label: "3.5\""}
  ;entry {value: 4.0  color {color_code: "139/26/26"} label: "4\""}
  ;entry {value: 5.0  color {color_code: "255/0/255"} label: "5\""}
  ;entry {value: 6.0  color {color_code: "205/0/205"} label: "6\""}
  ;entry {value: 7.0  color {color_code: "139/0/139"} label: "7\""}
  ;entry {value: 8.0  color {color_code: "238/64/0"}  label: "8\""}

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

   return colors
end

;---------------------------------------------------------------------
;The testing color.
undef("get_test_precip_colors")
function get_test_precip_colors()
local rgbs
begin
  ;entry {value: 0.01 color {color_code: "0/139/0"}   label: "0.01\""}
  ;entry {value: 0.05 color {color_code: "0/205/0"}   label: "0.05\""}
  ;entry {value: 0.1  color {color_code: "0/238/0"}   label: "0.1\""}
  ;entry {value: 0.5  color {color_code: "0/255/0"}   label: "0.5\""}
  ;entry {value: 1.0  color {color_code: "255/255/0"} label: "1.0\""}
  ;entry {value: 1.5  color {color_code: "205/205/0"} label: "1.5\""}
  ;entry {value: 2.0  color {color_code: "255/165/0"} label: "2.0\""}
  ;entry {value: 2.5  color {color_code: "255/127/0"} label: "2.5\""}
  ;entry {value: 3.0  color {color_code: "255/48/48"} label: "3.0\""}
  ;entry {value: 3.5  color {color_code: "205/38/38"} label: "3.5\""}
  ;entry {value: 4.0  color {color_code: "139/26/26"} label: "4\""}
  ;entry {value: 5.0  color {color_code: "255/0/255"} label: "5\""}
  ;entry {value: 6.0  color {color_code: "205/0/205"} label: "6\""}
  ;entry {value: 7.0  color {color_code: "139/0/139"} label: "7\""}
  ;entry {value: 8.0  color {color_code: "238/64/0"}  label: "8\""}

   rgbs = (/ (/255, 255, 255,   0/), \
             (/  0, 139, 255, 128/), \
             (/  0, 205, 255, 196/), \
             (/  0, 238, 255, 255/), \
             (/  0, 255, 255, 255/), \
             (/255, 255, 255, 255/), \
             (/205, 205, 255, 255/), \
             (/255, 165, 255, 255/), \
             (/255, 127, 255, 255/), \
             (/255,  48, 255, 255/), \
             (/205,  38, 255, 255/), \
             (/139,  26, 255, 255/), \
             (/255,   0, 255, 255/), \
             (/205,   0, 255, 255/), \
             (/139,   0, 255, 255/), \
             (/238,  64, 255, 255/), \
             (/128,  32, 255, 255/) /)

   colors = rgbs/255.

   return colors
end

undef("get_precip_levels")
function get_precip_levels()
begin
   levels = (/0.01, 0.05, 0.10, 0.5, 1.0, 1.5, 2.0, \
              2.50, 3.00, 3.50, 4.0, 5.0, 6.0, 7.0, 8.0, 16.0/)

   return levels
end

undef("set_cn_fill_res")
procedure set_cn_fill_res(res:logical, levels:float, colors:float)
begin
   res@cnFillOn             = True              ; color plot desired
   res@cnLineLabelsOn       = False             ; turn off contour lines
   res@cnLinesOn            = False 
   res@cnFillMode           = "AreaFill"
  ;res@cnFillMode           = "RasterFill"
  ;res@cnRasterSmoothingOn  = True
   res@cnLevelSelectionMode = "ExplicitLevels"   ; set explicit contour levels
   res@cnLevels            := levels
   res@cnFillColors        := colors
   res@cnConstFEnableFill   = True ; so zoomed in that filed is const
   res@cnConstFLabelOn      = False

   res@lbLabelBarOn         = False
end

undef("set_cn_line_res")
procedure set_cn_line_res(res:logical, vStart:float, vEnd:float)
begin
   res@cnFillOn             = False

   res@tmXBLabelFontHeightF     = 2.5

   res@cnLinesOn                = True
   res@cnLineLabelsOn           = True            ; turn on/off contour lines
   res@cnLineColor              = "Yellow"        ; was 9 ... purple?
  ;res@cnLineDashPattern        = 1
   res@cnLineLabelInterval      = 4

   res@cnLineLabelPlacementMode = "constant"
   res@cnLineLabelFontColor     = "Yellow"

   res@cnLevelSelectionMode     = "ManualLevels"  ; manually set cont levels
   res@cnMinLevelValF           = vStart
   res@cnMaxLevelValF           = vEnd

   res@cnLevelSpacingF          = 4.0             ; spacing
  
   res@cnLineLabelFontHeightF   = 0.010
   res@cnLineLabelDensityF      = 2.0

   res@cnLineDashSegLenF        = 0.10
   res@cnLineThicknessF         = 2.80
end

undef("set_cn_line_res4zoom")
procedure set_cn_line_res4zoom(res:logical, zoomLevel:integer, vStart:float, vEnd:float)
begin
   res@cnLineLabelInterval    = 1
   res@cnLineLabelFontHeightF = 0.010
   res@cnLineLabelDensityF    = 2.0
   res@cnLineDashSegLenF      = 0.10
   res@cnLineThicknessF       = 3.00

   res@cnLineLabelPlacementMode = "constant"
   res@cnLineLabelFontColor     = "Yellow"

   res@cnLevelSelectionMode     = "ManualLevels"  ; manually set cont levels
   res@cnMinLevelValF           = vStart
   res@cnMaxLevelValF           = vEnd
   res@cnLevelSpacingF          = 4.0             ; spacing

   if(zoomLevel .le. 1) then
      res@cnLineLabelInterval    = 2
      res@cnLevelSpacingF        = 16.0
      res@cnLineLabelFontHeightF = 0.016
      res@cnLineLabelDensityF    = 2.0
      res@cnLineDashSegLenF      = 0.10
      res@cnLineThicknessF       = 3.00
      return
   end if

   if(zoomLevel .eq. 2) then
      res@cnLineLabelInterval    = 2
      res@cnLevelSpacingF        = 8.0
      res@cnLineLabelFontHeightF = 0.008
      res@cnLineLabelDensityF    = 2.0
      res@cnLineDashSegLenF      = 0.10
      res@cnLineThicknessF       = 3.00
      return
   end if

   if(zoomLevel .eq. 3) then
      res@cnLineLabelInterval    = 2
      res@cnLevelSpacingF        = 4.0             
      res@cnLineLabelFontHeightF = 0.004
      res@cnLineLabelDensityF    = 2.0
      res@cnLineDashSegLenF      = 0.10
      res@cnLineThicknessF       = 3.00
      return
   end if

   if(zoomLevel .eq. 4) then
      res@cnLineLabelInterval    = 1
      res@cnLevelSpacingF        = 4.0
      res@cnLineLabelFontHeightF = 0.002
      res@cnLineLabelDensityF    = 2.0
      res@cnLineDashSegLenF      = 0.10
      res@cnLineThicknessF       = 3.00
      return
   end if

   if(zoomLevel .eq. 5) then
      res@cnLineLabelInterval    = 1
      res@cnLevelSpacingF        = 4.0
      res@cnLineLabelFontHeightF = 0.001
      res@cnLineLabelDensityF    = 1.0
      res@cnLineDashSegLenF      = 0.10
      res@cnLineThicknessF       = 3.00 
      return
   end if

   if(zoomLevel .eq. 6) then
      res@cnLineLabelInterval    = 1
      res@cnLevelSpacingF        = 4.0
      res@cnLineLabelFontHeightF = 0.0005
      res@cnLineLabelDensityF    = 1.0
      res@cnLineDashSegLenF      = 0.10
      res@cnLineThicknessF       = 3.00
      return
   end if

   if(zoomLevel .gt. 6) then
      res@cnLineLabelInterval    = 1
      res@cnLevelSpacingF        = 4.0
      res@cnLineLabelFontHeightF = 0.020 / 2^(zoomLevel - 6)
      res@cnLineLabelDensityF    = 1.0
      res@cnLineDashSegLenF      = 0.20
      res@cnLineThicknessF       = 3.00
   end if

  ;if(zoomLevel .gt. 6) then
  ;   res@cnLineLabelInterval    = 1
  ;   res@cnLevelSpacingF        = 1.0 / 2^(zoomLevel - 6)
  ;   res@cnLineLabelFontHeightF = 0.020 / 2^(zoomLevel - 6)
  ;   res@cnLineLabelDensityF    = 2.0
  ;   res@cnLineDashSegLenF      = 0.20
  ;   res@cnLineThicknessF       = 3.00
  ;end if
end

undef("set_plot_region")
procedure set_plot_region(res, wePoint:float, nsPoint:float, \
                          xStart:integer, yStart:integer)
begin
   res@mpMinLatF = tofloat(nsPoint(yStart+1))
   res@mpMaxLatF = tofloat(nsPoint(yStart))
   res@mpMinLonF = tofloat(wePoint(xStart))
   res@mpMaxLonF = tofloat(wePoint(xStart+1))
end

undef("recursive_fill_1d")
procedure recursive_fill_1d(nbgn:integer, nend:integer, var:float, lvl:integer)
local ncnt
begin
   ncnt = (nbgn + nend) / 2
   var(ncnt) = 0.5 * (var(nbgn) + var(nend))

   new_lvl = lvl - 1
   if(new_lvl .lt. 1) then
      return
   end if

   recursive_fill_1d(nbgn, ncnt, var, new_lvl)
   recursive_fill_1d(ncnt, nend, var, new_lvl)
end

undef("recursive_fill_2d")
procedure recursive_fill_2d(nbgn:integer, nend:integer, var:float, lvl:integer)
local ncnt
begin
   ncnt = (nbgn + nend) / 2
   var(ncnt, :) = 0.5 * (var(nbgn, :) + var(nend, :))

   new_lvl = lvl - 1
   if(new_lvl .lt. 1) then
      return
   end if

   recursive_fill_2d(nbgn, ncnt, var, new_lvl)
   recursive_fill_2d(ncnt, nend, var, new_lvl)
end

undef("reset_colors_and_levels")
procedure reset_colors_and_levels(res, vmin:float, vmax:float, \
                                  global_colors:float, global_levels:float, \
                                  additional_zoomLevel:integer)
local ibgn, iend, nbgn, nend, num_level, local_colors, local_levels
begin
   if(additional_zoomLevel .lt. 1) then
      return
   end if

   if(additional_zoomLevel .gt. 5) then
      print("Added levels " + additional_zoomLevel + " is too much.")
      print("We suggest that you add no more than 5 levels.")
      return
   end if

  ;delete(res@cnFillColors)
  ;delete(res@cnLevels)

  ;print("global_levels = " + global_levels)

   ibgn = 0
   do i = 1, dimsizes(global_levels) - 2
      ibgn = i - 1
      if(vmin .lt. global_levels(i)) then
         break
      end if
   end do

   iend = 0
   do i = 1, dimsizes(global_levels) - 1
      iend = i
      if(vmax .le. global_levels(i)) then
         break
      end if
   end do

   if(iend .le. ibgn) then
      iend = ibgn + 1
   end if

  ;print("vmin = " + vmin + ", vmax = " + vmax)
  ;print("level(" + ibgn + ") = " + global_levels(ibgn) \
  ;  + ", level(" + iend + ") = " + global_levels(iend))

   num_level = 1 + (iend - ibgn) * (additional_zoomLevel + 1)
   local_levels = new((/num_level/), float)
   local_colors = new((/num_level + 1, 4/), float)

   local_colors(0, :) = global_colors(0, :)

   do i = ibgn, iend - 1
      nbgn = (i - ibgn) * (additional_zoomLevel + 1)
      nend = nbgn + additional_zoomLevel + 1
      local_levels(nbgn) = global_levels(i)
      local_levels(nend) = global_levels(i+1)

      local_colors(nbgn+1, :) = global_colors(i+1, :)
      local_colors(nend+1, :) = global_colors(i+2, :)

      do n = 1, additional_zoomLevel
        ;local_levels(nbgn+n) = 0.5 * (local_levels(nbgn + n - 1) + local_levels(nend))
        ;local_colors(nbgn+n+1, 0) = 0.5 * (local_colors(nbgn + n, 0) + local_colors(nend+1, 0))
        ;local_colors(nbgn+n+1, 1) = 0.5 * (local_colors(nbgn + n, 1) + local_colors(nend+1, 1))
        ;local_colors(nbgn+n+1, 2) = 0.5 * (local_colors(nbgn + n, 2) + local_colors(nend+1, 2))
        ;local_levels(nbgn+n) = 0.5 * (local_levels(nbgn + n - 1) + local_levels(nend))
        ;local_colors(nbgn+n+1, 3) = local_colors(nbgn + n, 3)

         local_levels(nend-n) = 0.5 * (local_levels(nbgn) + local_levels(nend+1-n))
         local_colors(nend+1-n, 0) = 0.5 * (local_colors(nbgn + 1, 0) + local_colors(nend+2-n, 0))
         local_colors(nend+1-n, 1) = 0.5 * (local_colors(nbgn + 1, 1) + local_colors(nend+2-n, 1))
         local_colors(nend+1-n, 2) = 0.5 * (local_colors(nbgn + 1, 2) + local_colors(nend+2-n, 2))

         local_colors(nend+1-n, 3) = local_colors(nend+1, 3)
      end do
   end do

  ;print("num_level = " + num_level)
  ;print("local_levels = " + local_levels)
  ;print("local_colors = " + local_colors(:, 0:2))

   res@cnLevels     := local_levels
   res@cnFillColors := local_colors
end

undef("get_fog_colors")
function get_fog_colors()
local rgbs
begin
   rgbs = (/ (/255, 255, 255,   0/), \
             (/ 16,  77, 140, 111/), \
             (/  0, 138,   0, 128/), \
             (/  0, 203,   0, 192/), \
             (/123, 255,   0, 255/), \
             (/239, 239,   0, 255/), \
             (/255, 125,   0, 255/), \
             (/206,   0,   0, 255/), \
             (/140,   0,   0, 255/), \
             (/140,   0,   0, 255/), \
             (/140,   0,   0, 255/) /)

   colors = rgbs/255.

   return colors
end

undef("get_fog_levels")
function get_fog_levels()
begin
   return (/0.2, 0.5, 0.7, 1, 1.4, 1.7, 2.0, 2.3, 5.0, 20.0/)
end

undef("get_icing_colors")
function get_icing_colors()
local rgbs
begin
   rgbs = (/(/  0,   0,   0,   0/), \
            (/  0,   0,   0,   0/), \
            (/155, 205, 154, 100/), \
            (/  1,   1, 247, 200/), \
            (/255, 123, 180, 255/), \
            (/255, 255, 255, 255/)/)

   colors = rgbs/255.

   return colors
end

undef("get_icing_levels")
function get_icing_levels()
begin
   return (/0.125, 0.25, 0.50, 0.75,1.0/)
end

undef("get_turbulence_colors")
function get_turbulence_colors()
local rgbs
begin
  ;rgbs = (/(/255,   0,   0, 255/), \
  ;         (/255, 255,   0, 255/), \
  ;         (/ 18, 205,   2, 255/), \
  ;         (/ 16, 179, 236, 255/), \
  ;         (/142,   0, 134, 128/), \
  ;         (/  0,   0,   0,   0/), \
  ;         (/  0,   0,   0,   0/)/)
  ;colors = rgbs(::-1, :)/255.

   rgbs = (/(/255, 255, 255,   0/), \
            (/  0,   0,   0,   0/), \
            (/142,   0, 134, 128/), \
            (/ 16, 179, 236, 255/), \
            (/ 18, 205,   2, 255/), \
            (/255, 255,   0, 255/), \
            (/255,   0,   0, 255/), \
            (/255,   0,   0, 255/), \
            (/255,   0,   0, 255/), \
            (/255,   0,   0, 255/) /)
   colors = rgbs/255.

   return colors
end

undef("get_turbulence_levels")
function get_turbulence_levels()
begin
   return (/0.05, 0.1, 0.4, 1.0, 1.6, 2.5, 5.0, 10.0, 40.0/)
end

undef("get_vorticity_colors")
function get_vorticity_colors()
local rgbs
begin
   rgbs = (/(/255, 255, 255,   0/), \
            (/  0,   0,   0,   0/), \
            (/142,   0, 134, 128/), \
            (/ 16, 179, 236, 255/), \
            (/ 18, 205,   2, 255/), \
            (/255, 255,   0, 255/), \
            (/255,   0,   0, 255/), \
            (/255,   0,   0, 255/), \
            (/255,   0,   0, 255/), \
            (/255,   0,   0, 255/) /)
   colors = rgbs/255.

   return colors
end

undef("get_vorticity_levels")
function get_vorticity_levels()
begin
   return (/0.05, 0.1, 1.0, 2.0, 4.0, 8.0, 16.0, 32.0, 64.0/)
end

undef("set_vc_res")
;procedure set_vc_res(res:logical, brbsize:float, brbline:float, brbcolor:integer)
procedure set_vc_res(res:logical, brbsize:float, brbline:float, brbcolor:string)
begin
   res@vcGlyphStyle             = "WindBarb"         ; select wind barbs
   res@vcRefMagnitudeF          = 1                ; make vectors larger
   res@vcRefLengthF             = brbsize
   res@vcWindBarbLineThicknessF = brbline        ;Thickness
   res@vcWindBarbTickSpacingF   = 0.125
   res@vcMonoWindBarbColor      = True
   res@vcWindBarbColor          = brbcolor
   res@vcPositionMode           = "ArrowHead"

   res@vcWindBarbScaleFactorF   = 1.94

   res@gsnDraw                  = False                   ; do not draw the plot
   res@gsnFrame                 = False
end

undef("get_text_res")
;function get_text_res(height:float, thickness:float, color:integer)
function get_text_res(height:float, thickness:float, color:string)
begin
   txres                  = True
   txres@txFont           = "helvetica-bold"
  ;txres@txFontQuality    = True
   txres@txFontColor      = color
   txres@txFontHeightF    = height
   txres@txFontThicknessF = thickness

   txres@gsnDraw          = True
   txres@gsnFrame         = False

   return txres
end


undef("get_gtg_colors")
function get_gtg_colors()
local rgbs
begin
   rgbs = (/(/255, 255, 255,   0/), \
            (/  0,   0,   0,   0/), \
            (/142,   0, 134, 128/), \
            (/ 18, 205,   2, 255/), \
            (/255, 255,   0, 255/), \
            (/255,   0,   0, 255/), \
            (/255,   0, 255, 255/) /)
   colors = rgbs/255.

   return colors
end

undef("get_gtg_levels")
function get_gtg_levels()
begin
   return (/0.0, 0.25, 0.50, 0.75, 1.0, 1.25/)
end

;------------------------------------------------------------
;procedure to setup plot resource for:productName
undef("set_plot_res")
procedure set_plot_res(productName:string, res:logical)
begin
   if(productName .eq. "wind") then
      return
   end if

   if(productName .eq. "icing") then
      colors = get_icing_colors()
      levels = get_icing_levels()

      set_cn_fill_res(res, levels, colors)
      return
   end if

   if((productName .eq. "precip") .or. (productName .eq. "convec_precip")) then
      colors = get_precip_colors()
      levels = get_precip_levels()

      set_cn_fill_res(res, levels, colors)
      return
   end if

   if(productName.eq."fog") then
      colors = get_fog_colors()
      levels = get_fog_levels()
      set_cn_fill_res(res, levels, colors)
      return 
   end if

   if(productName.eq."surface_contours") then
     ;minslp = min(var_180)
     ;maxslp = max(var_180)

     ;sval = tofloat(4 * (toint(minslp)/4 - 1))
     ;eval = tofloat(4 * (toint(maxslp)/4 + 1))

     ;set_cn_line_res(res, sval, eval)
      set_cn_line_res(res, 800.0, 1200.0)
      return
   end if

   if(productName.eq."test") then
      colors = get_precip_colors()
      levels = get_precip_levels()

      set_cn_fill_res(res, levels, colors)

      return
   end if

  ;if(productName.eq."vorticity") then
  ;   colors = get_vorticity_colors()
  ;   levels = get_vorticity_levels()
  ;   set_cn_fill_res(res, levels, colors)
  ;   return
  ;end if

   if((productName.eq."DTF") .or. (productName.eq."EllrodIndex") .or. \
      (productName.eq."RichardsonNumberTendency") .or. \
      (productName.eq."BrownIndex") .or. (productName.eq."CCAT") .or.  \
      (productName.eq."NCSU1") .or. (productName.eq."UBF") .or. \
      (productName.eq."EDR") .or. (productName.eq."SIGW") .or. \
      (productName.eq."Ri") .or. (productName.eq."GTG") .or. \
      (productName.eq."HSF4wind") .or. (productName.eq."HSF4rh") .or. \
      (productName.eq."VSF4wind") .or. (productName.eq."VSF4rh")) then
      colors = get_gtg_colors()
      levels = get_gtg_levels()
      set_cn_fill_res(res, levels, colors)

      return
   end if

   res@cnFillOn             = True              ; color plot desired
   res@cnLineLabelsOn       = False             ; turn off contour lines
   res@cnLinesOn            = False
   res@cnFillMode           = "AreaFill"
   res@cnConstFEnableFill   = True ; so zoomed in that filed is const
   res@cnConstFLabelOn      = False

   res@lbLabelBarOn         = False
end

