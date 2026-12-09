;------------------------------------------------------------------
;external EXT_LIB "/wxtiles/whuang/gfs/gtg.so"
 external EXT_LIB "/wxtiles/whuang/plot_gfs2/gtg.so"
;------------------------------------------------------------------
;Load local functions
;TURB_HOME = "/wxtiles/whuang/plot_gfs2"

 load "$TURB_HOME/date_utils.ncl"
 load "$TURB_HOME/wxtiles_utils.ncl"
 load "$TURB_HOME/wxtiles_resource.ncl"

 load "$TURB_HOME/decode_pirep.ncl"
 load "$TURB_HOME/plot_pirep.ncl"

 load "$TURB_HOME/gen_turb_stats_file.ncl"
 load "$TURB_HOME/record_pirep_stats.ncl"


;------------------------------------------------------------------
undef("get_pirep_scale_res")
function get_pirep_scale_res()
begin
   res                     = True                   ; plot mods desired
   res@gsnDraw             = False
   res@gsnFrame            = False
   res@gsnMaximize         = True                   ; maximize plot in frame
   res@xyLineColor         = "green"
   res@xyLineThicknessF    = 2.0
  ;res@xyDashPatterns      = 0                      ; solid line
  ;res@gsLineColor         = "green"

   res@tiMainFontColor     = "blue"

  ;res@tmXBBorderOn       = True
   res@tmBorderLineColor  = "blue"
   res@tmXBLabelFontColor = "blue"
   res@tmXBMajorLineColor = "blue"
   res@tmXBMinorLineColor = "blue"
   res@tmXTLabelFontColor = "blue"
   res@tmXTMajorLineColor = "blue"
   res@tmXTMinorLineColor = "blue"
   res@tmYLLabelFontColor = "blue"
   res@tmYLMajorLineColor = "blue"
   res@tmYLMinorLineColor = "blue"
   res@tmYRLabelFontColor = "blue"
   res@tmYRMajorLineColor = "blue"
   res@tmYRMinorLineColor = "blue"

   return res
end

;------------------------------------------------------------------
undef("pirep_scale")
procedure pirep_scale(statsFile:file, productName:string, rec:integer, \
                      int:integer, var:float, obs:float, fcst:float, \
                      res:logical, mkres:logical, debug:logical)
begin
   dims = dimsizes(rec)
   ntims = dims(0)
   nlevs = dims(1)

  ;--------------------------------------------------------------------
   printMinMax(var, True)

   vmin = min(var)
   vmax = max(var)

   if("EDR" .eq. productName) then
      vmin = 0.0
      vmax = 1.2
   end if

   if("SIGW" .eq. productName) then
      vmin = 0.0
      vmax = 6.0
   end if
  ;--------------------------------------------------------------------

   res@tiMainString = "Scatter Plot for " + productName

   if(debug)
      wks  = gsn_open_wks("x11", productName)
   else
      wks  = gsn_open_wks("png", "s_" + productName)
   end if

   nx = 6
   ny = 9
   x = fspan(vmin, vmax, nx)
   y = fspan(0.0, 8.0, ny)

   plot = gsn_csm_xy(wks, x, y, res)        ; create plot

  ;------------------------------------------------------------------

   n = 0
   do j = 0, ntims - 1
   do i = 0, nlevs - 1
     ;print("j = " + j + ", i = " + i + ", rec(j,i) = " + rec(j,i))

      if(ismissing(rec(j,i))) then
         continue
      end if

      do k = 0, rec(j, i) - 1
         if(int(j,i,k) .gt. 0) then
           ;obs(n) = tofloat(int(j,i,k))
            obs(n) = int(j,i,k)
            fcst(n) = var(j,i,k)
            n = n + 1
         end if
      end do
   end do
   end do

  ;print("Markers: " + n)
  ;print("obs: " + obs(0:n-1) + ", fcst = " + fcst(0:n-1))

   dum = gsn_add_polymarker(wks, plot, fcst(0:n-1), obs(0:n-1), mkres)

   draw(plot)   ; Drawing the XY plot will also draw the markers we just added.
   frame(wks)

   delete([/dum, plot, wks/])
end

;------------------------------------------------------------------
undef("pirep_marker")
procedure pirep_marker(statsFile:file, productName:string, rec:integer, \
                       int:integer, var:float, debug:logical)
begin
   dims = dimsizes(rec)
   ntims = dims(0)
   nlevs = dims(1)

  ;--------------------------------------------------------------------
   printMinMax(var, True)

   vmin = min(var)
   vmax = max(var)

   if("EDR" .eq. productName) then
      vmin = 0.0
      vmax = 1.2
   end if

   if("SIGW" .eq. productName) then
      vmin = 0.0
      vmax = 6.0
   end if

   if("DTF" .eq. productName) then
      vmin = -20.0
      vmax =  40.0
   end if

   if("CCAT" .eq. productName) then
     ;vmin = -2.0e-6
     ;vmin = -2.0e-7
      vmin = -1.0e-7
      vmax =  1.0e-7
     ;vmax =  2.0e-7
     ;vmax =  2.0e-6
   end if

   if("EllrodIndex" .eq. productName) then
     ;vmin = -0.001
     ;vmin = -0.0005
      vmin = -0.0002
      vmax =  0.001
     ;vmax =  0.003
   end if

   if("NCSU1" .eq. productName) then
     ;vmin = -1.0e-7
     ;vmin = -2.0e-8
     ;vmin = -1.0e-8
     ;vmin = -2.0e-9
      vmin = -1.0e-9
      vmax =  1.0e-9
     ;vmax =  2.0e-9
     ;vmax =  1.0e-8
     ;vmax =  2.0e-8
     ;vmax =  1.0e-7
   end if

   if("UBF" .eq. productName) then
     ;vmin =  0.0
     ;vmin = -1.0e-7
      vmin = -5.0e-8
      vmax =  1.0e-7
     ;vmax =  2.0e-7
     ;vmax =  5.0e-7
   end if

   if("Frontogenesis" .eq. productName) then
     ;vmin = -0.1e-5
      vmin = -8.0e-7
      vmax =  8.0e-7
     ;vmax =  0.1e-5
   end if

   if("BrownIndex" .eq. productName) then
      vmin = -100.0
      vmax =  400.0
     ;vmax = 1200.0
   end if

   if("RichardsonNumber" .eq. productName) then
     ;vmin = -30.0
      vmin = -20.0
      vmax =  10.0
     ;vmax =  20.0
   end if
  ;--------------------------------------------------------------------
  ;Set plotting parameters
   color_array           = (/"green", "red", "blue"/)
   res                   = True
   res@xyLineThicknesses = (/  1.0, 2.0, 3.0/)
   res@xyLineColors      = color_array
   res@xyDashPatterns    = (/0, 1, 2/)
   res@xyMarkLineMode    = "MarkLines"
   res@xyMarkers         = (/6, 11, 16/)
   res@xyMarkerColors    = color_array
   res@tiMainString      = "Scale Plot with markers for " + productName

  ;--------------------------------------------------------------------
   if(debug)
      wks  = gsn_open_wks("x11", productName)
   else
      wks  = gsn_open_wks("png", "s_" + productName)
   end if

  ;--------------------------------------------------------------------
   nx = 21
   ny = 11
   x = fspan(vmin, vmax, nx)
   y = fspan(0.0, 1.0, ny)

  ;--------------------------------------------------------------------
   freq = new((/3, nx/), float)
   wgts = (/0.0, 0.0, 0.0/)

   dx = x(1) - x(0)
   xl = x - 0.5*dx
   xr = x + 0.5*dx

   freq = 0.0

  ;------------------------------------------------------------------
   do j = 0, ntims - 1
   do i = 0, nlevs - 1
      if(ismissing(rec(j,i))) then
         continue
      end if

      do k = 0, rec(j, i) - 1
         if(int(j,i,k) .gt. 0) then
            do n = 0, nx - 1
               if((var(j,i,k) .ge. xl(n)) .and. (var(j,i,k) .lt. xr(n))) then
                  if(int(j,i,k) .eq. 2) then
                     freq(0, n) = freq(0, n) + 1.0
                     wgts(0) = wgts(0) + 1.0
                  end if

                  if(int(j,i,k) .eq. 3) then
                     freq(1, n) = freq(1, n) + 1.0
                     wgts(1) = wgts(1) + 1.0
                  end if

                  if(int(j,i,k) .eq. 4) then
                     freq(2, n) = freq(2, n) + 1.0
                     wgts(2) = wgts(2) + 1.0
                  end if

                  break
               end if
            end do
         end if
      end do
   end do
   end do

   freq(0, :) = freq(0, :) / wgts(0)
   freq(1, :) = freq(1, :) / wgts(1)
   freq(2, :) = freq(2, :) / wgts(2)
  ;------------------------------------------------------------------

   plot = gsn_csm_xy(wks, x, freq, res)

   delete([/freq, wgts, plot, wks/])
end

;------------------------------------------------------------------

 if(.not. isdefined("debug")) then
    debug = False
 end if

 if(isdefined("pirepStatsFile")) then
    pirep_stats_flnm = pirepStatsFile
 else
    pirep_stats_flnm = "/wxtiles/whuang/gfs_data/pirep_stats.nc"
 end if

 if(.not. fileexists(pirep_stats_flnm)) then
    gen_turb_stats_file(pirep_stats_flnm)
 end if

 print("")
 print("Score for: " + pirep_stats_flnm)

;------------------------------------------------------------------
 productList = (/"EDR", "SIGW", "DTF", \
                 "CCAT", "EllrodIndex", "NCSU1", "UBF", \
                 "BrownIndex", "RichardsonNumber"/)
 nprds = dimsizes(productList)

 int_index = (/"NEG", "SMTH-LGT", "LGT", "LGT-MOD", "MOD", \
               "MOD-SEV", "SEV", "SEV-EXTM", "EXTM"/)
 nidx = dimsizes(int_index)

;------------------------------------------------------------------
 statsFile = addfile(pirep_stats_flnm, "r")

 rec = statsFile->rec
;lat = statsFile->lat
;lon = statsFile->lon
;alt = statsFile->alt
;typ = statsFile->typ
 int = statsFile->int

;print(rec)
;printVarSummary(rec)

 nmobs = get_turb_total_obs(rec)
 total_num_obs = sum(nmobs)

;printVarSummary(int)
;print("nmobs = " + nmobs)

 obs  = new((/total_num_obs/), float)
 fcst = new((/total_num_obs/), float)

;------------------------------------------------------------------
 res = get_pirep_scale_res()

 mkres                    = True
 mkres@gsMarkerIndex      = 1
 mkres@gsMarkerColor      = "Red"
 mkres@gsMarkerSizeF      = 0.01
 mkres@gsMarkerThicknessF = 2.0

;------------------------------------------------------------------
 do m = 0, nprds - 1
    productName = productList(m)
    print("")
    print("productName: " + productName + ", total obs: " + total_num_obs)

    var := statsFile->$productName$

   ;printVarSummary(var)

   ;pirep_scale(statsFile, productName, rec, int, var, obs, fcst, \
   ;            res, mkres, debug)
    pirep_marker(statsFile, productName, rec, int, var, debug)
 end do

 delete([/pirep_stats_flnm, statsFile, rec, int, var, obs, fcst, productList/])

