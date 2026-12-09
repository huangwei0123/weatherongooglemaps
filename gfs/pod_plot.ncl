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
undef("plot_pirep_pod")
procedure plot_pirep_pod(pirep_stats_flnm:string, debug:logical)
begin
   statsFile = addfile(pirep_stats_flnm, "r")

   int_index = (/"NEG", "SMTH-LGT", "LGT", "LGT-MOD", "MOD", \
                 "MOD-SEV", "SEV", "SEV-EXTM", "EXTM"/)
   nidx = dimsizes(int_index)

   productName = "GTG"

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

   x = fspan(0.0, 1.0, 11)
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

   res@tiMainString = "POD Plot for " + productName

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
   anl = new((/total_num_obs/), float)
   fac = 1.0/8.0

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
            obs(n) = int(j,i,k) * fac
            anl(n) = var(j,i,k) * fac
            n = n + 1
         end if
      end do
   end do
   end do

  ;print("Markers: " + n)
  ;print("obs: " + obs(0:n-1) + ", anl: " + anl(0:n-1))

  ;tmp = obs/anl
   tmp = anl/obs

  ;dum = gsn_add_polymarker(wks, plot, obs(0:n-1), anl(0:n-1), mkres)
  ;dum = gsn_add_polymarker(wks, plot, tmp(0:n-1), anl(0:n-1), mkres)
   dum = gsn_add_polymarker(wks, plot, anl(0:n-1), tmp(0:n-1), mkres)

   draw(plot)   ; Drawing the XY plot will also draw the markers we just added.
   frame(wks)

   delete([/dum, plot, wks/])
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

 print("")
 print("POD plot for: " + pirep_stats_flnm)

 plot_pirep_pod(pirep_stats_flnm, debug)

