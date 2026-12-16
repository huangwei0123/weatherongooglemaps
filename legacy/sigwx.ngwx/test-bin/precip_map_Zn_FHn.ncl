;************************************************
; precip_map_Zn_FHn.ncl
;************************************************
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_code.ncl" 
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_csm.ncl"  
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/contributed.ncl"   
;************************************************
begin
;********************************************************
;  Display parameter sets ...
zoomList_n=(/0,1,2,3,4,5,6/)
zPixelList_n=(/256,512,1024,2048,4096,8192,16384/)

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

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

pixel=zPixelList_n(zoomLevel)         ; z4 = 4096      ; used to set the wks width and height.

;************************************************
; read in GRIB2 file
;************************************************
setfileoption("grib2","TimePeriodSuffix",False)
a = addfile(inFile,"r")

if ( productName .eq. "precip" )
  gfsVar = "APCP_P8_L1_GLL0_acc"  ; Total Precipitation
else
  gfsVar = "ACPCP_P8_L1_GLL0_acc" ; Convective Precipitation
end if
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Unless you setfileoption(grib2, "TimePeriodSuffix", False) ...
; conv_precip  = ACPCP_P8_L1_GLL0_acc   for f006
; conv_precip  = ACPCP_P8_L1_GLL0_acc6h for f012 .. f384
; total_precip = APCP_P8_L1_GLL0_acc    for f006
; total_precip = APCP_P8_L1_GLL0_acc6h  for f012 .. f384

;;; prcp = a->$gfsVar$(:,:)
 prcp = a->$gfsVar$

;printVarSummary(prcp)
;printMinMax(prcp, True)

;units :       kg m-2
;Original total precipitation has units kg/m-2.
;We need to convert it inches:
 factor = 0.0393701
 prcp@units = "inch"
 prcp = factor * prcp
;************************************************

;printVarSummary(prcp)
;printMinMax(prcp, True)

;;; wks_type="png"
;;; wks_type="x11"
wksType@wkWidth = pixel
wksType@wkHeight = pixel
wksType@wkBackgroundOpacityF = 0.0
wks = gsn_open_wks(wksType,outFile)

 rgbs = (/ (/255, 255 ,255,   0/), \
           (/ 78, 204,  67, 128/), \
  (/46, 178,  57,255/), \
  (/30, 153,  61,255/), \
 (/255, 255 ,102,255/), \
 (/255, 204, 102,255/), \
 (/255, 136,  76,255/), \
 (/255, 100,  50,255/), \
 (/255,  25 , 25,255/), \
 (/204,  61,  61,255/), \
 (/165,  49,  49,255/), \
 (/237,   0 ,237,255/), \
           (/237,   0, 137, 255/), \
           (/137,   3, 105, 255/), \
           (/137, 103, 205, 255/), \
           (/137, 133,  15, 255/) /)

 colors = rgbs/255. 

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
 res@lbLabelBarOn = debugLEGEND
 res@cnLevels             = (/0.01, 0.05, 0.1, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0, 6.0, 7.0, 8.0/)
 res@cnFillColors         = colors

 res@gsnAddCyclic         = True

if (isdefined("areafill"))
  res@cnFillMode           = "area fill"
else
  res@cnFillMode           = "RasterFill"
  res@cnRasterSmoothingOn  = True
end if

plot = gsn_csm_contour_map(wks,prcp,res)  ; create the plot

end
