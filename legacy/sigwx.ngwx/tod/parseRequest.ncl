;--------------------------------------------------------------
;The parser
undef("parseRequest")
procedure parseRequest(qString:string, opt)
local sTmp, sz, myArray
begin
   baseZoomLevel = 6

   myArray=str_split(qString,"|")
   sz=dimsizes(myArray)

   outDir = "."

   do i=0,sz-1
      sTmp=str_split(myArray(i),"=")
      if(dimsizes(sTmp) .ne. 2) then
         delete(sTmp)
         continue
      end if

      if("req" .eq. sTmp(0)) then
         opt@req=toint(sTmp(1))
      end if 
  
      if("productName" .eq. sTmp(0)) then
         opt@productName=sTmp(1) 
         continue
      end if 

      if("minX" .eq. sTmp(0)) then
         opt@ctx=toint(sTmp(1))
         continue
      end if 

      if("maxX" .eq. sTmp(0)) then
         opt@maxX=toint(sTmp(1))
         continue
      end if 

      if("minY" .eq. sTmp(0)) then
         opt@cty=toint(sTmp(1))
         continue
      end if 

      if("maxY" .eq. sTmp(0)) then
         opt@maxY=toint(sTmp(1))
         continue
      end if 

      if("zoomLevel" .eq. sTmp(0)) then
         opt@zoomLevel=toint(sTmp(1))
         continue
      end if 

      if("flPressure" .eq. sTmp(0)) then
         opt@flPressure=sTmp(1)
         continue
      end if 

      if("ncFile180" .eq. sTmp(0)) then
         opt@ncFile180=sTmp(1)
         continue
      end if 

      if("outDir" .eq. sTmp(0)) then
         outDir=sTmp(1)
         continue
      end if 

      if("fcHour" .eq. sTmp(0)) then
         opt@fcHour=toint(sTmp(1))
         continue
      end if 

      if("pid" .eq. sTmp(0)) then
         opt@pid=toint(sTmp(1))
      end if 
   end do

   if(opt@zoomLevel .ge. baseZoomLevel) then
      factor = toint(2^(opt@zoomLevel - baseZoomLevel))
      opt@ctx = opt@ctx / factor
      opt@cty = opt@cty / factor
   end if

   diritems = str_split(outDir, "/")
   numitems = dimsizes(diritems)
   if(numitems .gt. 1) then
      opt@outDir = "/" + str_join(diritems(0:numitems-2), "/")
   end if

  ;print("Request string: " + qString)
  ;print("productName: " + opt@productName)
  ;print("ctx = " + opt@ctx + ", cty =" + opt@cty + ", opt@zoomLevel = " + opt@zoomLevel)
  ;print("fcHour = " + opt@fcHour + ", flPressure = " +  opt@flPressure)
  ;print("ncFile180: " + opt@ncFile180)
  ;print("outDir:" + opt@outDir)

   delete([/sTmp, sz, myArray/])
end 

