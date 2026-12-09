;--------------------------------------------------------------
;The parser
undef("parseRequest")
procedure parseRequest(qString:string, productName:string, \
                       ctx:integer, cty:integer, \
                       zoomLevel:integer, fcHour:integer, \
                       flPressure:string, ncFile360:string, \
                       outDir:string)
local sTmp, sz, myArray, maxX, maxY, ncFile180, pid
begin
   baseZoomLevel = 6

   myArray=str_split(qString,"|")
   sz=dimsizes(myArray)

   do i=0,sz-1
      sTmp=str_split(myArray(i),"=")
      if(dimsizes(sTmp) .ne. 2) then
         delete(sTmp)
         continue
      end if
  
      if("productName" .eq. sTmp(0)) then
         productName=sTmp(1) 
         continue
      end if 

      if("minX" .eq. sTmp(0)) then
         ctx=toint(sTmp(1))
         continue
      end if 

      if("maxX" .eq. sTmp(0)) then
         maxX=toint(sTmp(1))
         continue
      end if 

      if("minY" .eq. sTmp(0)) then
         cty=toint(sTmp(1))
         continue
      end if 

      if("maxY" .eq. sTmp(0)) then
         maxY=toint(sTmp(1))
         continue
      end if 

      if("zoomLevel" .eq. sTmp(0)) then
         zoomLevel=toint(sTmp(1))
         continue
      end if 

      if("flPressure" .eq. sTmp(0)) then
         flPressure=sTmp(1)
         continue
      end if 

      if("ncFile180" .eq. sTmp(0)) then
         ncFile180=sTmp(1)
         continue
      end if 

      if("ncFile30" .eq. sTmp(0)) then
         ncFile360=sTmp(1)
         continue
      end if 

      if("outDir" .eq. sTmp(0)) then
         outDir=sTmp(1)
         continue
      end if 

      if("fcHour" .eq. sTmp(0)) then
         fcHour=toint(sTmp(1))
         continue
      end if 

      if("pid" .eq. sTmp(0)) then
         pid=toint(sTmp(1))
      end if 
   end do

   if(zoomLevel .ge. baseZoomLevel) then
      factor = toint(2^(zoomLevel - baseZoomLevel))
      ctx = ctx / factor
      ctx = ctx / factor
   end if

  ;print("Request string: " + qString)
  ;print("productName: " + productName)
  ;print("ctx = " + ctx + ", cty =" + cty + ", zoomLevel = " + zoomLevel)
  ;print("fcHour = " + fcHour + ", flPressure = " +  flPressure)
  ;print("ncFile360: " + ncFile360)
  ;print("outDir:" + outDir)
end 

