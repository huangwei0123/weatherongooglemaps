load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_code.ncl" 
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_csm.ncl"  
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/contributed.ncl"   
;************************************************
begin
;*********
; not a meaningful change, this comment.  Just testing GitLab.
;********************************************************
;  Display parameter sets ...
zoomList_n=(/0,1,2,3,4,5,6/)
zPixelList_n=(/256,512,1024,2048,4096,8192,16384/)
zNLatList_n=(/5,7,9,19,37,73,145/)
zNLonList_n=(/4,8,16,36,72,144,288/)
zBarbSizeList_n=(/0.05,0.03,0.02,0.01,0.005,0.0025,0.00125/)
zTempSizeList_n=(/0.025,0.015,0.01,0.005,0.0025,0.00125,0.000625/)
;zoom="4"        ; only used for output filename
pixel=zPixelList_n(zoomLevel)         ; z4 = 4096      ; used to set the wks width and height.
nlat=zNLatList_n(zoomLevel)           ; z4 = 37       ; number of displyed wind barbs and temp values            
nlon=zNLonList_n(zoomLevel)           ; z4 = 72        ;
brbsize=zBarbSizeList_n(zoomLevel)    ; z4 = 0.005
tmpsize=zTempSizeList_n(zoomLevel)    ; z4 = 0.0025

flPressureList_str=(/"1000","850","700","600","500","400","300","250","200","150","100"/)
flPressureList_n=(/100000,85000,70000,60000,50000,40000,30000,25000,20000,15000,10000/)
fLevelPressure=flPressureList_n(get1Dindex(flPressureList_str, flPressure))

brb_blk=7
brb_grn=3
tmp_blk=7
tmp_grn=3
;********************************************************
res = True               ; plot mods desired

  res@mpProjection      = "Mercator"       ; choose projection
  res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  res@mpPerimOn         = True             ; turn off box around plot
  res@mpOutlineOn             = False            ; turn on  outline
  res@mpFillOn          = False
   res@mpLimitMode  = "LatLon"
   res@mpMinLatF            =   -85.0
    res@mpMaxLatF          =    85.0 
    res@mpMinLonF           =  -180
    res@mpMaxLonF          =   180
 
  ;;;;;;res@cnFillOn          = False              ; color plot desired
  ;;;;;;res@cnLineLabelsOn    = False             ; turn off contour lines
  res@mpShapeMode  = "FreeAspect"
  res@vpXF            = 0                 ; make plot bigger
  res@vpYF            = 1  
  res@vpWidthF        = 1
  res@vpHeightF       = 1
  res@vcGlyphStyle            = "WindBarb"         ; select wind barbs 
  res@vcRefMagnitudeF         = 1                ; make vectors larger
  res@vcRefLengthF            = brbsize     
  res@vcWindBarbLineThicknessF = brb_grn        ;Thickness
  res@vcWindBarbTickSpacingF  = 0.125   ;
  res@vcMonoWindBarbColor = True
  res@vcWindBarbColor	 =  9
 res@vcPositionMode = "ArrowHead"
  
   res@vcWindBarbScaleFactorF=1.94
  res@gsnDraw      =  False                   ; do not draw the plot
  res@gsnFrame     =  False
;********************************
  sres=True
  sres@mpProjection      = "Mercator"       ; choose projection
  sres@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  sres@mpPerimOn         = True             ; turn off box around plot
  sres@mpOutlineOn             = False            ; turn on map outline
  sres@mpFillOn          = False
   sres@mpLimitMode  = "LatLon"
   sres@mpMinLatF            =   -85.0
   sres@mpMaxLatF          =    85.0 
   sres@mpMinLonF           =  -180
   sres@mpMaxLonF          =   180
  sres@mpShapeMode  = "FreeAspect"
  sres@vpXF            = 0                 ; make plot bigger
  sres@vpYF            = 1  
  sres@vpWidthF        = 1
  sres@vpHeightF       = 1
  sres@vcGlyphStyle            = "WindBarb"         ; select wind barbs 
  sres@vcRefMagnitudeF         = 1                ; make vectors larger
  sres@vcRefLengthF            = brbsize              ; ref vec length
  sres@vcWindBarbLineThicknessF = brb_blk        ;Thickness
  sres@vcWindBarbTickSpacingF  = 0.125   ;
  sres@vcMonoWindBarbColor = True
  sres@vcWindBarbColor	 =  1
 sres@vcPositionMode = "ArrowHead"
  
   sres@vcWindBarbScaleFactorF=1.94
  sres@gsnDraw      =  False                 ; do not draw the plot
  sres@gsnFrame     =  False


;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Color table info here: https://www.ncl.ucar.edu/Document/Graphics/ColorTables/gui_default.shtml
; 0=white; 1=black; 2=blue; 9=green; 15=yellow; 18=orange; 22=red

  txres               = True
  txres@txFontQuality = True
  txres@txFontHeightF = tmpsize
  txres@txFont        = "helvetica-bold"
  txres@txFontColor =17
  txres@txFontThicknessF= tmp_grn
;;;  txres@txFontColor =1
;;;  txres@txFontThicknessF= tmp_blk
  txres@gsnDraw      =  True                   ; do not draw the plot
  txres@gsnFrame     =  False
  
  stxres               = True
  stxres@txFontQuality = True
  stxres@txFontHeightF = tmpsize
  stxres@txFont        = "helvetica-bold"
   stxres@txFontColor =9
   stxres@txFontThicknessF= tmp_grn
  stxres@gsnDraw      =  True                 ; do not draw the plot
  stxres@gsnFrame     =  False

;************************************

;*****************************************
;i=6
;;; do while (i.le.72) ; beginning of the i-loop (fchHour)
;************************************************
; read in GRIB2 file
;************************************************
;  a = addfile("gfs_data/gfs." + sprinti("%0.2i", i) +".grib2","r")
  a = addfile(inFile,"r")

;************************************************
;;; get variables: temperature, longitude, latitude
;**********************************************
;lev_num=(/100000,85000,70000,60000,50000,40000,30000,25000,20000,15000,10000/)
;lev_str=(/"1000","850","700","600","500","400","300","250","200","150","100"/)

;****************************************************
;do ilev=0,10


    ;tt = a->TMP_P0_2L108_GLL0(:,:)
    lon = a->lon_0
    lat = a->lat_0
;;;    tt      = short2flt(a->TMP_P0_L100_GLL0({fLevelPressure},:,:))
    tt      = a->TMP_P0_L100_GLL0({fLevelPressure},:,:)
    tt = (/tt-273/)
;;;    uu      = short2flt(a->UGRD_P0_L100_GLL0({fLevelPressure},:,:))
    uu      = a->UGRD_P0_L100_GLL0({fLevelPressure},:,:)
;;;;;;;    vv      = short2flt(a->VGRD_P0_L100_GLL0({fLevelPressure},:,:))
    vv      = a->VGRD_P0_L100_GLL0({fLevelPressure},:,:)
lat=lat(::-1)
uu      = uu(::-1,:)
vv     =  vv(::-1,:)
tt       =  tt(::-1,:)

opt    = False

                         
   lat_grd = latGlobeF(nlat, "lat", "latitude" , "degrees_north")  ; 89S -> 89N
   lon_grd = lonGlobeF(nlon, "lon", "longitude", "degrees_east" )  ; 1.5E->358.5E

   uu_grd   = area_conserve_remap_Wrap (lon, lat, uu ,lon_grd, lat_grd, opt)
   vv_grd = area_conserve_remap_Wrap (lon, lat, vv ,lon_grd, lat_grd, opt)



;*******************************************************
; create plot
;************************************************
wks_type="png"

wks_type@wkWidth = pixel
wks_type@wkHeight = pixel
wks_type@wkBackgroundOpacityF = 0.0

;wks = gsn_open_wks(wks_type,"images/level4/wx_map_" + "zoom" + zoom + "_" + lev_str(ilev) + "_" + sprinti("%0.2i", i))         
wks = gsn_open_wks(wks_type,outFile)
  gsn_define_colormap(wks,"gui_default")
;**********************************************
opt    = False
   
; londim=dimsizes(lon_grd)
; latdim=dimsizes(lat_grd)



dims  = dimsizes(uu_grd)
    nlat  = dims(0)
    nlon  = dims(1)
    lat2d = conform_dims(dims,lat_grd,0)
    lon2d = conform_dims(dims,lon_grd,1)

  latind = ind_nearest_coord(lat_grd,lat,0)
  lonind = ind_nearest_coord(lon_grd,lon,0)
;**************************************





 
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Double-plotting to give outline/shadow effect ... 
;  plot2=gsn_csm_vector_map(wks,uu_grd,vv_grd,sres) 
   plot1=gsn_csm_vector_map(wks,uu_grd,vv_grd,res) 




do k=0,nlon-1
    labels = sprintf("%2.0f", tt(latind,lonind(k)))
    
    gsn_text(wks,plot1,labels, lon2d(:,k), lat2d(:,k),txres)
;    gsn_text(wks,plot1,labels, lon2d(:,k), lat2d(:,k),stxres)
end do
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
; Specific to winds ...
  draw(wks)      ; Now draw map with text strings and
  frame(wks)     ; advance the frame

 
;end do
end  


