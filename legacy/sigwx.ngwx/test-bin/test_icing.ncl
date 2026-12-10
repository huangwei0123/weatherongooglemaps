;************************************************
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_code.ncl" 
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/gsn_csm.ncl"  
load "$NCARG_ROOT/lib/ncarg/nclscripts/csm/contributed.ncl"   
;************************************************
begin
i=6

;************************************************
; read in GRIB2 file
;************************************************


setfileoption("grib2","TimePeriodSuffix",False)
  a = addfile(inFile,"r")
;   a = addfile("gfs_data/gfs.18.grib2","r")
;  a = addfile("gfs_data/gfs." + sprinti("%0.2i", i) +".grib2","r")
    lon = a->lon_0
    lat = a->lat_0


fl_lev= 50000

tmp_fl_lev=short2flt(a->TMP_P0_L100_GLL0({fl_lev},:,:))



tmp_fl_lev=(/tmp_fl_lev - 273/) 
;cld_fl_lev=short2flt(a->CLWMR_P0_L100_GLL0({fl_lev},:,:))*1000*fl_lev/((tmp_fl_lev+273)*288) ; covert CLW form kg/kg to g/kg

cld_fl_lev=short2flt(a->CLWMR_P0_L100_GLL0({fl_lev},:,:))*1000*1.29




printMinMax(cld_fl_lev,True)

;   if (any(tmp_fl_lev .le. 0 .and. cld_fl_lev .le. 0.6)) then
       T1D      = ndtooned (tmp_fl_lev)                  ; convert to 1D array
       CL1D      = ndtooned (cld_fl_lev)
       
       i1   = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.01 .and. CL1D.le.0.1); light   
       i11   = ind(T1D.le.-10. .and. CL1D.ge.0.01 .and. CL1D.le.0.6); light           ; all indices x1D > 504
       i2   = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.1 .and. CL1D.le.0.8) ; mod
       i3   = ind(T1D.le.-10. .and. CL1D.ge.0.6 .and. CL1D.le.1.2) ; mod
       i4   = ind(T1D.le.0. .and. T1D.ge.-10. .and. CL1D.ge.0.6 ) ; sev
       i5   = ind(T1D.le.-10. .and. CL1D.ge.1.2 ) ; sev
  
  
 if(any(ismissing(i11))) then i11(ind(ismissing(i11))) = 0 end if
 if(any(ismissing(i1))) then i1(ind(ismissing(i1))) = 0 end if
 if(any(ismissing(i2))) then i2(ind(ismissing(i2))) = 0 end if
 if(any(ismissing(i3))) then i3(ind(ismissing(i3))) = 0 end if
 if(any(ismissing(i4))) then i4(ind(ismissing(i4))) = 0 end if
 if(any(ismissing(i5))) then i5(ind(ismissing(i5))) = 0 end if

 ice=T1D*0.0
 
       ice(i1) = 0.26                           ; set all  array syntax
       ice(i11) = 0.26                           ; set all  array syntax
       ice(i2) = 0.51                           ; set all  array syntax
       ice(i3) = 0.52                           ; set all  array syntax
       ice(i4) = 0.76                           ; set all  array syntax
;       ice(i5) = 0.76                           ; set all  array syntax
delete(T1D)
delete(CL1D)



   print(dimsizes(i1))
   print(dimsizes(i11))
   print("up light icing")
   print(dimsizes(i2))
   print(dimsizes(i3))
   print(dimsizes(i4))

       icing  = onedtond(ice, dimsizes(tmp_fl_lev)); return to the original array

      printMinMax(ice,True)
 icing!1="lon"
 icing!0="lat"
 icing&lat = lat
 icing&lon = lon

;********************************************************
;  Display parameters
;***************************************
zoom= (/"0","1","2","3","4","5"/)
pixel= (/256,512,1024,2048,4096,8192/)
;***************************************************

;wks_type="png"
wks_type="x11"
do j=3,3
  wks_type@wkWidth = pixel(j)
   wks_type@wkHeight = pixel(j)
  wks_type@wkBackgroundOpacityF = 0.0
;wks = gsn_open_wks(wks_type,"images/turb_zoom" + zoom(j) + "_" + sprinti("%0.2i", i))
wks = gsn_open_wks(wks_type,"new_icing.png")
;colors = (/ (/255,255,255,0/), (/16,  77, 140, 64/), (/0, 138,   0, 128/), (/ 0, 203, 0, 192 /), (/123, 255, 0, 255 /),(/239, 239,   0, 255/), (/255,  125, 0, 255/),(/206, 0, 0, 255 /),(/140,0,0, 255/),(/255,255,255,0/) /)*1.0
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

;colors = (/(/255,255,255/),(/105,100,100/),(/18,205,2/), (/16,179,236/),(/255,255,255/)/) *1.0
colors = (/(/0,0,0/),(/105,100,100/),(/18,205,2/), (/16,179,236/),(/255,255,255/)/) *1.0
  colors = colors/255. 

;gsn_define_colormap(wks,colors)


res                   = True
  res@mpProjection      = "Mercator"       ; choose projection
  res@mpGridAndLimbOn   = False             ; turn on lat/lon lines
  res@mpPerimOn         = False             ; turn off box around plot
  res@mpFillOn          = False
  res@cnLinesOn         = False 
  res@mpOutlineOn       = True
  res@cnFillOn          = True              ; color plot desired
  res@cnLineLabelsOn    = False             ; turn off contour lines
   res@mpLimitMode  = "LatLon"
   res@mpMinLatF            = -85  ;5.0
    res@mpMaxLatF           =  85  ;35.0 
    res@mpMinLonF           = -180 ;105
    res@mpMaxLonF           = 180 ;140
;  res@vpXF            = 0                 ; make plot bigger
;  res@vpYF            = 1         
;  res@vpWidthF        = 1
;  res@vpHeightF       = 1
 res@cnLevelSelectionMode = "ExplicitLevels"   ; set explicit contour levels
; res@cnLevels       = (/0.001,0.429/)
res@cnLevels      = (/0.25,0.50,0.75,1/)
;res@cnLevels      = (/-80,0/)
;res@cnLevels       = (/-20,-10,-5,0,5,10,20/)
 res@cnFillColors = colors
  ;gsn_reverse_colormap(wks)
 precip1 = gsn_csm_contour_map(wks,icing,res)  ; create the plot
end do
end  
  