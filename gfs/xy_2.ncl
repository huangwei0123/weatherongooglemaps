;---Read in data
 f   = addfile ("$NCARG_ROOT/lib/ncarg/data/cdf/uv300.nc","r")
 u   = f->U 

 wks = gsn_open_wks ("x11","xy")

;---Set plotting parameters
 res                   = True
 res@xyLineThicknesses = (/  1.0, 2.0, 3.0/)
 res@xyLineColors      = (/"blue", "red", "green"/)

 data2      = new((/3,dimsizes(u&lat)/),float)
 data2(0,:) = u(0,:,{82})
 data2(1,:) = u(0,:,{0})
 data2(2,:) = u(0,:,{-69})

 res@xyDashPattern  = 0                    
 res@xyMarkLineMode = "MarkLines"           
 res@xyMarkers      = (/6,11,16/)            
 res@xyMarkerColors = (/"blue","red","green"/)

 res@tiMainString      = "Multiple line XY plot with markers" 

 plot  = gsn_csm_xy (wks,u&lat,data2,res)

