;************************************************
; fog_map_Zn_FHn.ncl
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

;;; i=6                                                          
;;; do while (i.le.72)
;************************************************
; read in GRIB2 file
;************************************************
  a = addfile(inFile,"r")

;setfileoption("grib2","TimePeriodSuffix",False)
;;;   a = addfile("gfs_data/gfs.t00z.pgrb2f12.grib2","r")
;;;  a = addfile("gfs_data/gfs." + sprinti("%0.2i", i) +".grib2","r")
    lon = a->lon_0
    lat = a->lat_0
;;;    t850 = short2flt(a->TMP_P0_L100_GLL0({85000},:,:)-273)
    t850 = a->TMP_P0_L100_GLL0({85000},:,:)-273
    ;t2m = short2flt(a->TMP_P0_L103_GLL0({2},:,:)-273)
;;;    t2m = short2flt(a->TMP_P0_L100_GLL0({100000},:,:)-273)
    t2m = a->TMP_P0_L100_GLL0({100000},:,:)-273
    ;rh2m = short2flt(a->RH_P0_L103_GLL0(:,:))
;;;    rh2m = short2flt(a->RH_P0_L100_GLL0({100000},:,:))
    rh2m = a->RH_P0_L100_GLL0({100000},:,:)
   ; printVarSummary (rh2m)
;;;    uu850 = short2flt(a->UGRD_P0_L100_GLL0({85000},:,:))
    uu850 = a->UGRD_P0_L100_GLL0({85000},:,:)
;;;    vv850 = short2flt(a->VGRD_P0_L100_GLL0({85000},:,:))
    vv850 = a->VGRD_P0_L100_GLL0({85000},:,:)
    w850 = sqrt(uu850^2+vv850^2)

    B= (log(rh2m/100) + ((17.27 * t2m) / (237.3 + t2m))) / 17.27
    
    td2m= (237.3 * B) / (1 - B)
   
       fsi=  4 * t2m - 2 * (td2m+t850) + (w850*1.94)
nfsi = (55-fsi)/24
 if (any(isnan_ieee(nfsi))) then
      value = -1.e20
      replace_ieeenan (nfsi, value, 0)
      nfsi@_FillValue = value
  end if
  
  
 nfsi!1="lon"
 nfsi!0="lat"
 nfsi&lat = lat
 nfsi&lon = lon

;;; printMinMax(nfsi,True)


wks_type="png"
;;; do j=0,5
wks_type@wkWidth = pixel
wks_type@wkHeight = pixel
wks_type@wkBackgroundOpacityF = 0.0

wks = gsn_open_wks(wks_type,outFile)

;;; fog rgba colors? ...
colors = (/ (/255,255,255,0/), (/16,  77, 140, 111/), (/0, 138,   0, 128/), (/ 0, 203, 0, 192 /), (/123, 255, 0, 255 /),(/239, 239,   0, 255/), (/255,  125, 0, 255/),(/206, 0, 0, 255 /),(/140,0,0, 255/),(/255,255,255,0/) /)*1.0

;;; fog colors ...
;;; colors = (/ (/255,255,255/), (/16,  77, 140/), (/0, 138,   0/), (/ 0, 203, 0/), (/123, 255, 0/),(/239, 239,   0/), (/255,  125, 0/),(/206, 0, 0/),(/140,0,0/),(/255,255,255/) /)*1.0

;;; fog2 colors ...
;;; colors = (/ (/255,255,255/), (/16,  77, 140/), (/0, 138,   0/), (/ 0, 203, 0/), (/123, 255, 0/),(/239, 239,   0/), (/255,  125, 0/),(/206, 0, 0/),(/140,0,0/),(/255,255,255/) /)*1.0

;;; precip colors ...
;;; colors = (/ (/255,255,255/),(/0,0,0/),(/255,255,255/), (/180,255,180/),(/78, 204,  67/), \
;  (/46, 178,  57/), \
;  (/30, 153,  61/), \
; (/255, 255 ,102/), \
; (/255, 204, 102/), \
; (/255, 136,  76/), \
; (/255, 100,  50/), \
; (/255,  25 , 25/), \
; (/204,  61,  61/), \
; (/165,  49,  49/), \
; (/237,   0 ,237/), \
; (/137, 103, 205/) /) * 1.0
; (/250, 240, 230/) /) * 1.0

  colors = colors/255. 

;;; gsn_define_colormap(wks,colors)


res                   = True
  res@mpProjection      = "Mercator"       ; choose projection
  res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  res@mpPerimOn         = False             ; turn off box around plot
  res@mpFillOn          = False
  res@cnLinesOn         = False 
  res@mpOutlineOn       = False
  res@cnFillOn          = True              ; color plot desired
  res@cnLineLabelsOn    = False             ; turn off contour lines
   res@mpLimitMode  = "LatLon"
   res@mpMinLatF            =   -85.0
    res@mpMaxLatF            =  85.0 
    res@mpMinLonF            = -180
    res@mpMaxLonF            = 180
  res@vpXF            = 0                 ; make plot bigger
  res@vpYF            = 1         
  res@vpWidthF        = 1
  res@vpHeightF       = 1
 res@cnLevelSelectionMode = "ExplicitLevels"   ; set explicit contour levels
; res@cnLevels       = (/0.001,0.429/)
;res@cnLevels      = (/0.001,0.143,0.286,0.429,0.971,1.714,2.857/)
res@cnLevels       = (/0.2,0.5,0.7,1,1.4,1.7,2.0,2.3/)
 res@cnFillColors = colors

if (isdefined("areafill"))
  res@cnFillMode           = "area fill"
else
  res@cnFillMode           = "RasterFill"
  res@cnRasterSmoothingOn  = True
end if
  
 precip1 = gsn_csm_contour_map(wks,nfsi,res)  ; create the plot

end
