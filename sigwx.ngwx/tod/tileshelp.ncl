;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;                                                                      ;
;                Copyright (C)  2015                                   ;
;        Universal weather and Aviation
;                All Rights Reserved                                   ;
;                                                                      ;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;                                                                      ;
;;  File:       tileshelp.ncl                                          ;
;;                                                                     ;
;;  Author:     Henry Butowsky                                         ;
;;              Universal Weather and Aviation                         ;
;;                                                                     ;
;;  Date:       30th April 2015                                        ; 
;;                                                                     ;
;;  Description: functions to help tile creation both OnDemand         ;
;;               and larger areas                                      ;
;;                                                                     ; 
;;                                                                     ;
;;               To use the functions and procedures in this script,   ;
;;               you must have the line:                               ;
;;                                                                     ; 
;;                   load "gsn_code.ncl"                               ;
;;                                                                     ;
;;       at the top of your NCL script, before the begin statement.    ;
;;                                                                     ;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;***********************************************************************
; convert a tilexy coord to lat/lon
; in google maps - tx is left-to -right 
;                  ty is top-to-bottom  
;**********************************************************************
undef("tile2latlon")
function tile2latlon(zoom:integer, tx:integer,ty:integer,opt360:integer)
local pi,z2,n,lat,lon,ret
begin
pi = 4.0d*atan(1.0d)

z2=2.0d^zoom
if(zoom.ge.1) then
 z1=2.0d^(zoom-1)
else 
 z1=1.0d
end if

if( opt360.eq.1) then

  if(tx.ge.0.and.tx.lt.z1) then
    lon=180.0d*(1.0d+ tx/z1)
  end if

  if(tx.ge.z1.and.tx.le.z2) then
    lon=180.0d*(tx/z1-1)
  end if
  
  if(tx.eq.z2) then
    lon=180.0d
  end if
end if

; use -180/180 range
if( opt360.eq.0 ) then
  lon=180.0d*(tx/z1-1)
end if



n=pi*(1.0- 2.0*ty / z2)

lat=180.0/pi * atan( 0.5*( exp(n)-exp(-n)))

ret=(/lat,lon/)

return(ret);
end

;***********************************************************************
; ty& zoom get a valid lon 
;**********************************************************************
undef("tile2lat")
function tile2lat(ty:numeric, zoom:numeric)
local n,lat,pi
begin
z2=2.0d^zoom
pi = 4.0d*atan(1.0d)
n=pi*(1.0d- 2.0d*ty / z2 )

lat=180.0d/pi * atan( 0.5d*( exp(n)-exp(-n)))

return(lat)

end   

;***********************************************************************
; return the cropped coo-ordinate variable that includes fmin/fmax
;**********************************************************************
undef("cropbounds")
function cropbounds(fmin:numeric,fmax:numeric,farray[*]:numeric)
local imin,imax,ret
begin

      dims=dimsizes(farray)
      d1=dims(0)-1
  
      
     imin=ind_nearest_coord(fmin,farray,0)       
      if(farray(imin).ge.fmin.and.imin.gt.0) then
        imin=imin-1
       end if

 
      
      imax=ind_nearest_coord(fmax,farray,0)       
      if(farray(imax).le.fmax.and.imax.lt.d1) then
        imax=imax+1
       end if
 

      return(farray(imin:imax))
end

;***********************************************************************
; get inclusive bounding indices from a coordinate variable
;**********************************************************************
undef("minmaxbounds")   
function minmaxbounds(fmin:numeric,fmax:numeric,farray[*]:numeric)
local imin,imax,ret
begin

      dims=dimsizes(farray)
      d1=dims(0)-1
  
      
      imin=ind_nearest_coord(fmin,farray,0)       
      if(farray(imin).ge.fmin.and.imin.gt.0) then
        imin=imin-1
       end if

 
      
      imax=ind_nearest_coord(fmax,farray,0)       
      if(farray(imax).le.fmax.and.imax.lt.d1) then
        imax=imax+1
       end if
 
      ret=(/imin,imax/)

      return(ret) 
end

undef("mydimsize")   
function mydimsize(farray[*]:numeric)
begin
    dims=dimsizes(farray)
    return(dims(0))
end

undef("ar")
function ar(farray[*]:numeric)
begin
    farray(1)=666
    return(0)
end


;***********************************************************************
; convert time from days since 1-1-1 to hours since date
;**********************************************************************
undef("timeDays2Hours")
function timeDays2Hours(timestamp:numeric , itime[*]:double)
local new_units,at,otime
begin

timestamp@units="seconds since 1970-1-1"
timestamp@calendar="standard"

at=cd_calendar(timestamp,0)
new_units="hours since "+at(0,0)+"-" + at(0,1) +"-" + at(0,2)+" "+ at(0,3)+":"+at(0,4)


otime=cd_convert(itime,new_units) 

; round up/down - this is ASSUMING THAT the new units has no minutes/seconds
otime=round(otime,0)
return(otime)
end

undef("reboundLon")   
function reboundLon(e:double, w:double,res:double)
local diff, ret,ep,wp
begin
ep=e
wp=w
diff=ep-wp
 ;if(diff.le.res) then 
 if(diff.le.350.0d*res) then 
   if(180.0d+wp.le.res) then
      wp=-180.0d 
      ep=ep+2*res
   ; else if(179.5d-ep.le.res) then
   ;    ep=179.5d 
   ;    wp=wp-2*res
   else
      wp=wp-res
      ep=ep+res;
   end if
 end if
 
 ret=(/ep,wp/)
 return(ret)
 
end 
  
undef("reboundLat")   
function reboundLat(n:double, s:double,res:double)
local diff, ret,np,sp
begin
np=n
sp=s
diff=np-sp
 ;if(diff.le.5.0d*res) then 
 if(diff.le.180.0d*res) then 
   if(90.0d-np.le.res) then
      np=90.0d
      sp=sp-2.0d*res
   else if(90.0d+sp.le.res) then
      sp=-90.0d
      np=np+2.0d*res
   else
      np=np+res
      sp=sp-res
   end if
   end if
 end if
 
 ret=(/np,sp/)
 return(ret)
 
end 

undef("add")
function add( x1[1]:double)
begin
x1=x1+1.0d

return (/x1/)      

end 
