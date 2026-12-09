;************************************************
; icing_map_Zn_FHn_FLPn.ncl
;************************************************
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_code.ncl" 
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_csm.ncl"  
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/contributed.ncl"   
;************************************************
begin
;********************************************************
;  Display parameter sets ...
zoomList_n=   (/   0,   1,    2,    3,    4,    5,     6 /)
zPixelList_n= (/ 256, 512, 1024, 2048, 4096, 8192, 16384 /)
flPressureList_str=(/"1000","850","700","600","500","400","300","250","200","150","100"/)
flPressureList_n=(/100000,85000,70000,60000,50000,40000,30000,25000,20000,15000,10000/)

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
fLevelPressure=flPressureList_n(get1Dindex(flPressureList_str, flPressure))


;************************************************
; read in GRIB2 file
;************************************************

  a = addfile(inFile,"r")
    lon = a->lon_0
    lat = a->lat_0
;    CTP_P15_L100_GLL0_max
 
;************************************************

fl_lev= 50000

;;; tmp_fl_lev=short2flt(a->TMP_P0_L100_GLL0({fLevelPressure},:,:))
tmp_fl_lev=a->TMP_P0_L100_GLL0({fLevelPressure},:,:)


tmp_fl_lev=(/tmp_fl_lev - 273/) 
;cld_fl_lev=short2flt(a->CLWMR_P0_L100_GLL0({fLevelPressure},:,:))*1000*fLevelPressure/((tmp_fl_lev+273)*288) ; covert CLW form kg/kg to g/kg

;;; cld_fl_lev=short2flt(a->CLWMR_P0_L100_GLL0({fLevelPressure},:,:))*1000*1.29
cld_fl_lev=a->CLWMR_P0_L100_GLL0({fLevelPressure},:,:)*1000*1.29

;printMinMax(cld_fl_lev,True)

;   if (any(tmp_fl_lev .le. 0 .and. cld_fl_lev .le. 0.6)) then
       T1D      = ndtooned (tmp_fl_lev)                  ; convert to 1D array
       CL1D      = ndtooned (cld_fl_lev)
       
       i1   = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.01 .and. CL1D.le.0.1); light   
       i11   = ind(T1D.le.-10. .and. CL1D.ge.0.01 .and. CL1D.le.0.6); light           ; all indices x1D > 504
       i2   = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.1 .and. CL1D.le.0.8) ; mod
       i3   = ind(T1D.le.-10. .and. CL1D.ge.0.6 .and. CL1D.le.1.2) ; mod
       i4   = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.6 ) ; sev
       i5   = ind(T1D.le.-10. .and. CL1D.ge.1.2 ) ; sev


;if(any(ismissing(i11))) then i11(ind(ismissing(i11))) = 0 end if
;if(any(ismissing(i1))) then i1(ind(ismissing(i1))) = 0 end if
;if(any(ismissing(i2))) then i2(ind(ismissing(i2))) = 0 end if
;if(any(ismissing(i3))) then i3(ind(ismissing(i3))) = 0 end if
;if(any(ismissing(i4))) then i4(ind(ismissing(i4))) = 0 end if
;if(any(ismissing(i5))) then i5(ind(ismissing(i5))) = 0 end if
  
 ice=where(T1D .lt. 0.0, 25.0*CL1D, 0.0)
 
 if(.not. any(ismissing(i1))) then
       ice(i1) = 0.25*(1.0 + (CL1D(i1) - 0.01)/0.1)
 end if
 if(.not. any(ismissing(i11))) then
       ice(i11) = 0.25*(1.0 + (CL1D(i11) - 0.01)/0.6)
 end if
 if(.not. any(ismissing(i2))) then
       ice(i2) = 0.50*(1.0 + (CL1D(i2) - 0.1)/0.7)
 end if
 if(.not. any(ismissing(i3))) then
       ice(i3) = 0.50*(1.0 + (CL1D(i3) - 0.6)/0.6)
 end if
 if(.not. any(ismissing(i4))) then
       ice(i4) = 0.75*(1.0 + (CL1D(i4) - 0.6)/0.6)
 end if
 if(.not. any(ismissing(i5))) then
       ice(i5) = 0.7*(1.0 + (CL1D(i5) - 1.2)/1.2)
 end if

delete(T1D)
delete(CL1D)

   ;print(dimsizes(i1))
   ;print(dimsizes(i11))
   ;print("up light icing")
   ;print(dimsizes(i2))
   ;print(dimsizes(i3))
   ;print(dimsizes(i4))

  icing  = onedtond(ice, dimsizes(tmp_fl_lev)); return to the original array

;;;   ice = short2flt(a->ICIP_P15_L100_GLL0_max({fLevelPressure},:,:) )

;;; printMinMax(ice, True)
 icing!1="lon"
 icing!0="lat"
 icing&lat = lat
 icing&lon = lon

;***************************************************

;;; wks_type="png"
;;; wks_type="x11"
wksType@wkWidth = pixel
wksType@wkHeight = pixel
wksType@wkBackgroundOpacityF = 0.0
wks = gsn_open_wks(wksType,outFile)


rgbs = (/(/0,0,0,0/),(/0,0,0,0/),(/155,205,154,100/),(/1,1,247,200/), \
         (/255,123,180,255/),(/255,255,255,255/)/)
colors= rgbs/255.

;gsn_define_colormap(wks,colors)


res                   = True
  res@mpProjection      = "Mercator"       ; choose projection
  res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  res@mpPerimOn         = False             ; turn off box around plot
  res@mpFillOn          = False
  res@cnLinesOn         = False 
;;;  res@mpOutlineOn       = True  
  res@mpOutlineOn       = debugMAP
  res@cnFillOn          = True              ; color plot desired
  res@cnLineLabelsOn    = False             ; turn off contour lines
   res@mpLimitMode  = "LatLon"
   res@mpMinLatF            = -85  ;5.0
    res@mpMaxLatF           =  85  ;35.0 
    res@mpMinLonF           = -180 ;105
    res@mpMaxLonF           = 180 ;140
    if (.not. debugSIZE)
      res@vpXF            = 0                 ; make plot bigger
      res@vpYF            = 1         
      res@vpWidthF        = 1
      res@vpHeightF       = 1
    end if
 res@cnLevelSelectionMode = "ExplicitLevels"   ; set explicit contour levels
 res@lbLabelBarOn = debugLEGEND

 res@cnLevels     = (/0.125,0.25,0.50,0.75,1/)
  res@cnFillColors = colors

if (isdefined("areafill"))
  res@cnFillMode           = "area fill"
else
  res@cnFillMode           = "RasterFill"
  res@cnRasterSmoothingOn  = True
end if

;;; plot = gsn_csm_contour_map(wks,ice,res)  ; create the plot
 plot = gsn_csm_contour_map(wks,icing,res)  ; create the plot

;print("icing(:, 180) = " + icing(:, 180))
end
