;--------------------------------------------------------------
;The parser
undef("parseRequest")
procedure parseRequest(req:integer, opt:logical)
begin
   ;preset some opt attributes

   opt@ctx=req[0]
   opt@cty=req[1]
   opt@zoomLevel=req[2]
   opt@fcHour=req[3]
   opt@flPressure=req[4]
   opt@productName=get_productname(req[6])

   if(req[7] .ge. 0) then
      opt = True
   else
      opt = False
   end if

   outDir = "."
   outFile = "./test.png"
   opt@repeat = 0

  ;opt@ncFile180=sTmp(1)

  ;if(opt@zoomLevel .gt. baseZoomLevel) then
  ;   factor = toint(2^(opt@zoomLevel - baseZoomLevel))
  ;   opt@ctx = opt@ctx / factor
  ;   opt@cty = opt@cty / factor
  ;end if

  ;diritems = str_split(outDir, "/")
  ;numitems = dimsizes(diritems)
  ;if(numitems .gt. 1) then
  ;   opt@outDir = "/" + str_join(diritems(0:numitems-2), "/")
  ;   opt@outFile = "/" + str_join(diritems(0:numitems-2), "/")
  ;end if

  ;print("productName: " + opt@productName)
  ;print("ctx = " + opt@ctx + ", cty =" + opt@cty + ", opt@zoomLevel = " + opt@zoomLevel)
  ;print("fcHour = " + opt@fcHour + ", flPressure = " +  opt@flPressure)
  ;print("ncFile180: " + opt@ncFile180)
  ;print("outDir:" + opt@outDir)
end 

