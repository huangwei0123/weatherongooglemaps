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

undef("get_precip_colors")
function get_precip_colors()
local rgbs
begin
  ;rgbs = (/ (/255, 255, 255,   0/), \
  ;          (/ 78, 204,  67, 128/), \
  ;          (/ 46, 178,  57, 255/), \
  ;          (/ 30, 153,  61, 255/), \
  ;          (/255, 255, 102, 255/), \
  ;          (/255, 204, 102, 255/), \
  ;          (/255, 136,  76, 255/), \
  ;          (/255, 100,  50, 255/), \
  ;          (/255,  25,  25, 255/), \
  ;          (/204,  61,  61, 255/), \
  ;          (/165,  49,  49, 255/), \
  ;          (/237,   0, 237, 255/), \
  ;          (/237,   0, 137, 255/), \
  ;          (/137,   3, 105, 255/), \
  ;          (/137, 103, 205, 255/), \
  ;          (/137, 133,  15, 255/) /)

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
             (/238,  64,   0, 255/) /)

   colors = rgbs/255. 

   return colors
end

undef("get_precip_levels")
function get_precip_levels()
begin
  ;levels = (/0.01, 0.025, 0.05, 0.1 , 0.25, 0.50, 1.00, 2.0, \
  ;           5.00, 10.00, 15.0, 20.0, 25.0, 50.0, 100.0/)

   levels = (/0.01, 0.05, 0.10, 0.5, 1.0, 1.5, 2.0, \
              2.50, 3.00, 3.50, 4.0, 5.0, 6.0, 7.0, 8.0/)

   return levels
end

undef("get_precip_res")
function get_precip_res(levels:float, colors:float)
begin
   res                   = True
   res@mpProjection      = "Mercator"       ; choose projection
   res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
   res@mpPerimOn         = False             ; turn off box around plot
   res@mpFillOn          = False
   res@mpOutlineOn       = False

   res@mpLimitMode       = "LatLon"
   res@mpMinLatF         =  -85.0
   res@mpMaxLatF         =   85.0
   res@mpMinLonF         = -180.0
   res@mpMaxLonF         =  180.0

  ;res@vpXF              = 0
  ;res@vpYF              = 1         
  ;res@vpWidthF          = 1
  ;res@vpHeightF         = 1

   res@cnFillOn             = True              ; color plot desired
   res@cnLineLabelsOn       = False             ; turn off contour lines
   res@cnLinesOn            = False 
   res@cnFillMode           = "AreaFill"
  ;res@cnFillMode           = "RasterFill"
  ;res@cnRasterSmoothingOn  = True
   res@cnLevelSelectionMode = "ExplicitLevels"   ; set explicit contour levels
   res@cnLevels             = levels
   res@cnFillColors         = colors
   res@cnConstFEnableFill   = True ; so zoomed in that filed is const
   res@cnConstFLabelOn      = False

   res@lbLabelBarOn         = False
   res@gsnAddCyclic         = True
   res@gsnLeftString        = ""
   res@gsnCenterString      = ""
   res@gsnRightString       = ""

   return res
end

undef("set_precip_region")
procedure set_precip_region(res, SEPoint, NWPoint)
begin
   res@gsnAddCyclic = False 

   res@mpMinLatF = tofloat(SEPoint(0))
   res@mpMaxLatF = tofloat(NWPoint(0))
   res@mpMinLonF = tofloat(NWPoint(1))
   res@mpMaxLonF = tofloat(SEPoint(1))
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

undef("reset_precip_colors_and_levels")
procedure reset_precip_colors_and_levels(res, vmin:float, vmax:float, \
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

   delete(res@cnFillColors)
   delete(res@cnLevels)

   ibgn = 0
   do i = 1, dimsizes(global_levels) - 2
      if(vmin .lt. global_levels(i)) then
         ibgn = i - 1
         break
      end if
   end do

   iend = 0
   do i = 1, dimsizes(global_levels) - 1
      if(vmax .le. global_levels(i)) then
         iend = i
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

   res@cnLevels     = local_levels
   res@cnFillColors = local_colors
end

