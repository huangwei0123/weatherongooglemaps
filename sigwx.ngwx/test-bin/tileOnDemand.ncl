load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_code.ncl" 
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_csm.ncl"  
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/contributed.ncl"   
;************************************************
begin
;*********
;********************************************************
;  Display parameters
;***************************************
;;; zoom="5"
pixel=256
nlat= 73       ; number of displyed wind barbs and temp values            
nlon= 144        ;
brbsize=0.0025
tmpsize=0.00125
brb_blk=7
brb_grn=3
tmp_blk=7
tmp_grn=3
;********************************************************
res = True               ; plot mods desired

  res@mpProjection      = "Mercator"       ; choose projection
  res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  res@mpPerimOn         = True             ; turn off box around plot
  res@mpOutlineOn             = True            ; turn on  outline
  res@mpFillOn          = False
   res@mpLimitMode  = "LatLon"
   res@mpMinLatF            =   lat_S
   res@mpMaxLatF           =   lat_N  
   res@mpMinLonF            = lon_W
   res@mpMaxLonF            = lon_E
 
;;;  res@cnFillOn          = False              ; color plot desired
;;;  res@cnLineLabelsOn    = False             ; turn off contour lines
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
   sres@mpMinLatF            =   lat_S
    sres@mpMaxLatF           =   lat_N  
    sres@mpMinLonF            = lon_W
    sres@mpMaxLonF            = lon_E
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


  txres               = True
  txres@txFontQuality = True
  txres@txFontHeightF = tmpsize
  txres@txFont        = "helvetica-bold"
  txres@txFontColor =1
  txres@txFontThicknessF= tmp_blk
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
i=6
do while (i.le.6)
;************************************************
; read in GRIB2 file
;************************************************
;;;  a = addfile("gfs_data/gfs." + sprinti("%0.2i", i) +".grib2","r")
;;;  a = addfile("/var/cache/ngwx/gfs_data/gfs.0p50." + sprinti("%0.2i", i) +".grib2","r")
  a = addfile(inFile,"r")

;************************************************
;;; get variables: temperature, longitude, latitude
;**********************************************
lev_num=(/100000,85000,70000,60000,50000,40000,30000,25000,20000,15000,10000/)
lev_str=(/"1000","850","700","600","500","400","300","250","200","150","100"/)

;****************************************************
do ilev=0,0


    ;tt = a->TMP_P0_2L108_GLL0(:,:)
    lon = a->lon_0
    lat = a->lat_0
    tt      = a->TMP_P0_L100_GLL0({lev_num(ilev)},:,:)
    tt = (/tt-273/)
    uu      = a->UGRD_P0_L100_GLL0({lev_num(ilev)},:,:)
    vv      = a->VGRD_P0_L100_GLL0({lev_num(ilev)},:,:)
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

;;;wks = gsn_open_wks(wks_type,"images/level4/sub_map_" + "zoom" + zoom + "_" + lev_str(ilev) + "_" + sprinti("%0.2i", i))         
;;;wks = gsn_open_wks(wks_type,"/var/cache/ngwx/raw-images/submap_" + "zoom" + zoom + "_" + lev_str(ilev) + "_" + sprinti("%0.2i", i))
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





 
 
  plot2=gsn_csm_vector_map(wks,uu_grd,vv_grd,sres) 
   plot1=gsn_csm_vector_map(wks,uu_grd,vv_grd,res) 




do k=0,nlon-1
    labels = sprintf("%2.0f", tt(latind,lonind(k)))
    
    gsn_text(wks,plot1,labels, lon2d(:,k), lat2d(:,k),txres)
    gsn_text(wks,plot1,labels, lon2d(:,k), lat2d(:,k),stxres)
end do

  draw(wks)      ; Now draw map with text strings and
  frame(wks)     ; advance the frame

 
end do
 
if (i.ge.48) then i=i+12
else i=i+6
end if

end do

 

end  


