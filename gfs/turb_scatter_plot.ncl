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
undef("plot_pirep_scatter")
procedure plot_pirep_scatter(pirep_stats_flnm:string, debug:logical)
begin
   statsFile = addfile(pirep_stats_flnm, "r")

   int_index = (/"NEG", "SMTH-LGT", "LGT", "LGT-MOD", "MOD", \
                 "MOD-SEV", "SEV", "SEV-EXTM", "EXTM"/)
   nidx = dimsizes(int_index)

   productList = (/"GTG", "EDR", "SIGW", "DTF", \
                   "CCAT", "EllrodIndex", "NCSU1", "UBF", \
                   "BrownIndex"/)
   nprds = dimsizes(productList)

   productName = productList(0)
  ;------------------------------------------------------------------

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

   mkres                    = True
   mkres@gsMarkerIndex      = 1
   mkres@gsMarkerColor      = "Red"
   mkres@gsMarkerSizeF      = 0.01
   mkres@gsMarkerThicknessF = 2.0

   x = ispan(0, 8, 1)*1.
   y = x

  ;--------------------------------------------------------------------
   rec = statsFile->rec
  ;lat = statsFile->lat
  ;lon = statsFile->lon
  ;alt = statsFile->alt
  ;typ = statsFile->typ
   int = statsFile->int

   dims = dimsizes(rec)
   ntims = dims(0)
   nlevs = dims(1)

  ;print(rec)
  ;printVarSummary(rec)

   nmobs = get_turb_total_obs(rec)
   total_num_obs = sum(nmobs)

  ;------------------------------------------------------------------

   do m = 0, nprds - 1
   productName = productList(m)
   res@tiMainString = "Scatter Plot for " + productName

   if(debug)
      wks  = gsn_open_wks("x11", productName)
   else
      wks  = gsn_open_wks("png", "s_" + productName)
   end if

   plot = gsn_csm_xy(wks, x, y, res)        ; create plot

  ;------------------------------------------------------------------
   var = statsFile->$productName$
  ;printVarSummary(var)
   print("")
   print("productName: " + productName + ", total obs: " + total_num_obs)

   obs  = new((/total_num_obs/), float)
   fcst = new((/total_num_obs/), float)
   ranv = random_uniform(-0.2, 0.2, total_num_obs)
  ;--------------------------------------------------------------------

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
            obs(n) = int(j,i,k) + ranv(n)
            fcst(n) = var(j,i,k)
            n = n + 1
         end if
      end do
   end do
   end do

   print("Markers: " + n)

   dum = gsn_add_polymarker(wks, plot, obs(0:n-1), fcst(0:n-1), mkres)

   draw(plot)   ; Drawing the XY plot will also draw the markers we just added.
   frame(wks)

   delete([/dum, plot, wks/])
   end do
end

;------------------------------------------------------------------
undef("plot_pirep_scattered_on_map")
procedure plot_pirep_scattered_on_map(pirep_stats_flnm:string, debug:logical)
begin
   statsFile = addfile(pirep_stats_flnm, "r")

   int_index = (/"NEG", "SMTH-LGT", "LGT", "LGT-MOD", "MOD", \
                 "MOD-SEV", "SEV", "SEV-EXTM", "EXTM"/)
   nidx = dimsizes(int_index)

   productList = (/"GTG", "EDR", "SIGW", "DTF", \
                   "CCAT", "EllrodIndex", "NCSU1", "UBF", \
                   "Ri"/)
   nprds = dimsizes(productList)

   productName = productList(0)
  ;------------------------------------------------------------------
   res                             = True
   res@gsnFrame                    = False   ; So we can draw markers
   res@gsnMaximize                 = True    ; affects ps, eps, pdf only
   res@gsnPaperOrientation         = "portrait"  ; force portrait

   res@tiMainString                = "Simulated Locations"

   res@mpMinLatF                   = 10.0
   res@mpMaxLatF                   = 65.0
   res@mpMinLonF                   = -140.0
   res@mpMaxLonF                   = -60.0
   res@mpCenterLonF                = -100.0

   res@mpFillOn                    = True
   res@mpOutlineDrawOrder          = "PostDraw"
   res@mpFillDrawOrder             = "PreDraw"
   res@mpOutlineBoundarySets       = "GeophysicalAndUSStates"
   res@mpUSStateLineColor          = "green" ;"Gray10"
   res@mpUSStateLineDashPattern    = 0

   res@pmTickMarkDisplayMode       = "Always"

  ;--------------------------------------------------------------------
   rec = statsFile->rec
   lat = statsFile->lat
   lon = statsFile->lon
  ;alt = statsFile->alt
  ;typ = statsFile->typ
   int = statsFile->int

   dims = dimsizes(rec)
   ntims = dims(0)
   nlevs = dims(1)

  ;print(rec)
  ;printVarSummary(rec)

   nmobs = get_turb_total_obs(rec)
   total_num_obs = sum(nmobs)

   obs  = new((/total_num_obs/), float)
   fcst = new((/total_num_obs/), float)

   lat1d = new((/total_num_obs/), float)
   lon1d = new((/total_num_obs/), float)

  ;------------------------------------------------------------------

   do m = 0, nprds - 1
   productName = productList(m)
   res@tiMainString = "Scatter Plot for " + productName

  ;wks  = gsn_open_wks("x11", productName)
   wks  = gsn_open_wks("png", "a_" + productName)

   map = gsn_csm_map(wks,res)

  ;------------------------------------------------------------------
   var = statsFile->$productName$
  ;printVarSummary(var)
   print("")
   print("productName: " + productName + ", total obs: " + total_num_obs)
  ;--------------------------------------------------------------------

   n = 0
   do j = 0, ntims - 1
   do i = 0, nlevs - 1
      if(ismissing(rec(j,i))) then
         continue
      end if

      do k = 0, rec(j, i) - 1
         if(int(j,i,k) .gt. 0) then
           ;obs(n) = tofloat(int(j,i,k))
            obs(n) = int(j,i,k)
            fcst(n) = var(j,i,k)
            lat1d(n) = lat(j,i,k)
            lon1d(n) = lon(j,i,k)
            n = n + 1
         end if
      end do
   end do
   end do

   print("Markers: " + n)

   mkres               = True
   mkres@gsMarkerColor = "Red"
   mkres@gsMarkerIndex = 17     ; Filled circle
   mkres@gsMarkerSizeF = 0.03

   map@locations = gsn_add_polymarker(wks, map, lon1d, lat1d, mkres)

   draw(map)
   frame(wks)

   delete([/map, wks/])
   end do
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

 plot_pirep_scatter(pirep_stats_flnm, debug)

;plot_pirep_scattered_on_map(pirep_stats_flnm)

