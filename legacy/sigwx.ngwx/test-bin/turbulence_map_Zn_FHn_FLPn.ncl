;************************************************
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_code.ncl" 
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_csm.ncl"  
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/contributed.ncl"   
;************************************************
begin
;;; i=6
;;; do while (i.le.12)
;*********
;********************************************************
;  Display parameter sets ...
zoomList_n=(/0,1,2,3,4,5,6/)
zPixelList_n=(/256,512,1024,2048,4096,8192,16384/)
; corresponding FL:       FL0   FL40  FL100  FL140  FL180  FL240  FL300  FL340  FL390  FL450  FL530
flPressureList_str=   (/"1000", "850", "700", "600", "500", "400", "300", "250", "200", "150", "100"/)
; flPressureList_n=   (/ 100000, 85000, 70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)
flPressureList_n=   (/ 97500, 85000, 70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)

; top alt in ft:        2000   7000   12000  16000  21000  27000  32000  36500  42000  49000  57000
; int (FL) alt in ft:     +0   4000   10000  14000  18000  24000  30000  34000  39000  45000  53000
; bot alt in ft:           0   2000    7000  12000  16000  21000  27000  32000  36500  42000  49000

flTopPressureList_n=(/ 92500, 75000,  65000, 55000, 45000, 35000, 25000, 20000, 15000, 10000,  7000/)
flPressureList_n=   (/ 97500, 85000,  70000, 60000, 50000, 40000, 30000, 25000, 20000, 15000, 10000/)
flBotPressureList_n=(/100000, 92500,  75000, 65000, 55000, 45000, 35000, 30000, 25000, 20000, 15000/)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;  Configure params for debug cases (i.e., params not specified == debug on x11 screen) ...
wksType="png" ; default, assumes nodebug.
if (isdefined("debugTTY"))
  debugMAP=True
  debugLEGEND=True
  debugSIZE=False
else
  debugTTY=False
  debugMAP=False
  debugLEGEND=False
  debugSIZE=False
end if

if (.not. isdefined("inFile"))
  inFile="/var/cache/ngwx/gfs_data/gfs.0p50.f024.grib2"
end if
if (.not. isdefined("outFile"))
  outFile=""
  wksType="x11"
  debugTTY=True
  debugMAP=True
  debugLEGEND=True
  debugSIZE=True
end if
if (.not. isdefined("zoomLevel"))
  zoomLevel = 1
end if
if (.not. isdefined("flPressure"))
  flPressure="300"
  wksType="x11"
  outFile=""
end if

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

pixel=zPixelList_n(zoomLevel)         ; z4 = 4096      ; used to set the wks width and height.
fTopPressure=flTopPressureList_n(get1Dindex(flPressureList_str, flPressure))
fIntPressure=flPressureList_n(get1Dindex(flPressureList_str, flPressure))
fBotPressure=flBotPressureList_n(get1Dindex(flPressureList_str, flPressure))

;************************************************
; read in GRIB2 file
;************************************************

setfileoption("grib2","TimePeriodSuffix",False)
  a = addfile(inFile,"r")

    lon = a->lon_0
    lat = a->lat_0
    plev = a->lv_ISBL0
alpha= 2.0/7.0
;;; alpha= 2/7 ; will always be zero unless changed to 2./7, but also need to change contour levels, etc.

;;; top_lev= 40000
;;; int_lev= 50000
;;; bot_lev= 70000

 hgt_top = a->HGT_P0_L100_GLL0({fTopPressure},:,:)
 hgt_int = a->HGT_P0_L100_GLL0({fIntPressure},:,:)
 hgt_bot = a->HGT_P0_L100_GLL0({fBotPressure},:,:)

    dif_z_top = hgt_top - hgt_int
    dif_z_bot = hgt_int - hgt_bot

    t_top = a->TMP_P0_L100_GLL0({fTopPressure},:,:)
    t_int = a->TMP_P0_L100_GLL0({fIntPressure},:,:)
    t_bot = a->TMP_P0_L100_GLL0({fBotPressure},:,:)

 theta_top = t_top * ((100000./fTopPressure)^alpha)
 theta_int = t_int * ((100000./fIntPressure)^alpha)
 theta_bot = t_bot * ((100000./fBotPressure)^alpha)

 ;print("min max for: t_top")
 ;printMinMax(t_top, True)
 ;print("min max for: theta_top")
 ;printMinMax(theta_top, True)

 uu_top = a->UGRD_P0_L100_GLL0({fTopPressure},:,:)
 vv_top = a->VGRD_P0_L100_GLL0({fTopPressure},:,:)
 uu_int = a->UGRD_P0_L100_GLL0({fIntPressure},:,:)
 vv_int = a->VGRD_P0_L100_GLL0({fIntPressure},:,:)
 uu_bot = a->UGRD_P0_L100_GLL0({fBotPressure},:,:)
 vv_bot = a->VGRD_P0_L100_GLL0({fBotPressure},:,:)

 avg_theta_top= (theta_top + theta_int)/ 2.
 avg_theta_bot= (theta_int + theta_bot)/ 2.
 dif_theta_top=   theta_top  - theta_int
 dif_theta_bot=   theta_int -  theta_bot
 
 dif_uu_top =  uu_top  - uu_int
 dif_uu_bot =  uu_int  - uu_bot
 dif_vv_top =  vv_top  - vv_int
 dif_vv_bot =  vv_int  - vv_bot

;wh;dif_theta_top = where(dif_theta_top.eq.0, 10^-6,dif_theta_top)
;wh;dif_theta_bot = where(dif_theta_bot.eq.0, 10^-6,dif_theta_bot)
dif_uu_top = where(dif_uu_top.eq.0, 10^-6,dif_uu_top)
dif_uu_bot = where(dif_uu_bot.eq.0, 10^-6,dif_uu_bot)
dif_vv_top = where(dif_vv_top.eq.0, 10^-6,dif_vv_top)
dif_vv_bot = where(dif_vv_bot.eq.0, 10^-6,dif_vv_bot)

 ;print("min max for: theta_bot")
 ;printMinMax(dif_theta_bot,True)
 ;print("min max for: dif_z_top")
 ;printMinMax(dif_z_top,True)

;   dif_vv_top@_FillValue = 0.
;   dif_uu_top@_FillValue = 0.
;   dif_vv_bot@_FillValue = 0.
;   dif_uu_bot@_FillValue = 0.

 RI_top = (9.89616 * dif_z_top * dif_theta_top )/ (avg_theta_top * (dif_uu_top^2 + dif_vv_top^2))
 RI_bot = (9.89616 * dif_z_bot * dif_theta_bot )/ (avg_theta_bot * (dif_uu_bot^2 + dif_vv_bot^2))
;RI_top@_FillValue = -9999.
;RI_bot@_FillValue = -9999.

 RI_top = where(RI_top .lt. 0.1, 0.1, RI_top) ;wh
 RI_bot = where(RI_bot .lt. 0.1, 0.1, RI_bot) ;wh

RI= (1/RI_top) + (1/RI_bot)
;RI=RI_top + RI_bot

 RI!0="lat"
 RI!1="lon"
 RI&lat = lat
 RI&lon = lon
 RI@_FillValue = -1.0e20
 RI = where(RI.gt.0.01, RI, RI@_FillValue) ;wh
;wh RI = where(RI.gt.0.1, RI, RI@_FillValue)
 ;print("min max for: RI")
 ;printMinMax(RI,True)
 ;printVarSummary(RI)
 RI = lonFlip(RI)
 ;printVarSummary(RI)

;********************************************************
;  Display parameters
;***************************************
;;; zoom= (/"0","1","2","3","4","5"/)
;;; pixel= (/256,512,1024,2048,4096,8192/)
;***************************************************

;;; wks_type="png"
;;; wks_type="x11"
wksType@wkWidth = pixel
wksType@wkHeight = pixel
wksType@wkBackgroundOpacityF = 0.0
wks = gsn_open_wks(wksType,outFile)

 rgbs = (/(/255,0,0,255/),(/255,255,0,255/),(/18,205,2,255/), (/16,179,236,255/),(/142,0,134,128/),(/0,0,0,0/),(/0,0,0,0/)/) ;wh
;wh rgbs = (/(/255,0,0/),(/255,255,0/),(/18,205,2/), (/16,179,236/),(/142,0,134/),(/255,255,255/)/)
 colors = rgbs(::-1, :)/255. 

res                   = True
  res@mpProjection      = "Mercator"       ; choose projection
  res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  res@mpPerimOn         = False             ; turn off box around plot
  res@mpFillOn          = False
  res@cnLinesOn         = False 
  res@mpOutlineOn       = debugMAP
  res@cnFillOn          = True              ; color plot desired
  res@cnLineLabelsOn    = False             ; turn off contour lines
   res@mpLimitMode  = "LatLon"
   res@mpMinLatF            =   -85.0
    res@mpMaxLatF            =  85.0 
    res@mpMinLonF            = -180
    res@mpMaxLonF            = 180
    if (.not. debugSIZE)
      res@vpXF            = 0                 ; make plot bigger
      res@vpYF            = 1         
      res@vpWidthF        = 1
      res@vpHeightF       = 1
    end if
 res@cnLevelSelectionMode = "ExplicitLevels"   ; set explicit contour levels
; res@cnLevels       = (/0.001,0.429/)
;;; res@cnLevels      = (/-2.5,-1.6,-1,-0.4/) ;;; so-so if alpha is 2/7 (int), but not if 2.0/7
 res@cnLevels      = (/0.05, 0.1, 0.4, 1.0, 1.6, 2.5/) ; should work with alpha=2.0/7 ;wh
;wh res@cnLevels      = (/0.1, 0.4, 1.0, 1.6, 2.5/) ; should work with alpha=2.0/7
;res@cnLevels      = (/-5000,-1000/)
;res@cnLevels       = (/-20,-10,-5,0,5,10,20/)
 res@cnFillColors = colors
 res@lbLabelBarOn = debugLEGEND
  ;gsn_reverse_colormap(wks)

if (isdefined("areafill"))
  res@cnFillMode           = "area fill"
else
  res@cnFillMode           = "RasterFill"
  res@cnRasterSmoothingOn  = True
end if

 plot = gsn_csm_contour_map(wks,RI,res)  ; create the plot
  
end
