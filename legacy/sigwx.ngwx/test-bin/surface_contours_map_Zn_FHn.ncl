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
pixel=zPixelList_n(zoomLevel)         ; z4 = 4096      ; used to set the wks width and height.

;;;;;; do while (i.le.72)
;************************************************
; read in GRIB2 file
;************************************************
setfileoption("grib2","TimePeriodSuffix",False)
a = addfile(inFile,"r")

    lon = a->lon_0
    lat = a->lat_0
;;;    slp = short2flt(a->PRMSL_P0_L101_GLL0(:,:))
    slp = a->PRMSL_P0_L101_GLL0(:,:)
    slp = (/ slp/100 /)



wks_type="png"
wks_type@wkWidth = pixel
wks_type@wkHeight = pixel
wks_type@wkBackgroundOpacityF = 0.0
wks = gsn_open_wks(wks_type,outFile)




res                   = True
  res@mpProjection      = "Mercator"       ; choose projection
  res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  res@mpPerimOn         = False             ; turn off box around plot
  res@mpFillOn          = False
  res@cnLinesOn         = True 
  res@mpOutlineOn       = False  
  res@cnLineLabelsOn    = True          ; turn off contour lines
  res@cnLineDashSegLenF          = 0.070
  res@cnLineLabelInterval        = 1
  res@cnLineLabelPlacementMode = "constant"
  

  res@mpLimitMode  = "LatLon"
   res@mpMinLatF            =  -85.0
    res@mpMaxLatF           =   85.0 
    res@mpMinLonF           =  -180
    res@mpMaxLonF           =   180
  res@vpXF            = 0                 ; make plot bigger
  res@vpYF            = 1         
  res@vpWidthF        = 1
  res@vpHeightF       = 1

 res@tmXBLabelFontHeightF = 2.5
  res@cnLevelSelectionMode 	= "ManualLevels"  ; manually set cont levels
 res@cnLineLabelDensityF   = 4
  res@cnLevelSpacingF           = 4            ; spacing
;  res@cnLineThicknessF          = 4.10            ; change line thickness
  res@cnLineThicknessF          = 2.80            ; change line thickness
  res@cnLineColor = "Yellow"          ; was 9 ... purple?
  res@cnLineLabelFontColor = "Yellow" ; was 9
 res@cnLineLabelFontHeightF   = 0.0035  

 map = gsn_csm_contour_map(wks,slp,res)

end
