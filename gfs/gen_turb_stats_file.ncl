;--------------------------------------------------------------------
undef("define_a_stats_variable")
procedure define_a_stats_variable(vname:string, fout:file, basevar:float)
begin
   var = basevar
   var@long_name = vname
   filevardef(fout, vname, typeof(var) , getvardims(var))

   filevarattdef(fout, vname, var)
end

;--------------------------------------------------------------------
undef("gen_turb_stats_file")
procedure gen_turb_stats_file(flnm:string)
begin
   system("rm -f " + flnm)  ; remove if exists
   fout = addfile(flnm, "c")     ; open output file

  ;--------------------------------------------------------------------
  ;explicitly declare file definition mode. Improve efficiency.
   setfileoption(fout,"DefineMode",True)

  ;--------------------------------------------------------------------
  ;create global attributes of the file
   fAtt               = True            ; assign file attributes
   fAtt@title         = "Stats file for pireps"
   fAtt@source_file   = "https://www.aviationweather.gov/adds/dataserver_current/httpparam?dataSource=pireps&requestType=retrieve&format=csv&hoursBeforeNow=1"
   fAtt@creation_date = systemfunc ("date")  
   fileattdef(fout, fAtt)

  ;--------------------------------------------------------------------
   fp_list = (/1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100/)
   fh_list = (/   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530/)

  ;--------------------------------------------------------------------
   lev = 100 * fp_list
   lev@units = "Pa"
   lev@long_name = "Pressure"
   lev!0 = "lev"

   nlev = dimsizes(lev)

   flev = 100 * fh_list
   flev@units = "Feet"
   flev@long_name = "Flight Level"
   flev!0 = "lev"

   ntim = 1
   time = 1464350400.0d
   time@long_name = "Epoch time"
   time@units     = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                        ; do NOT use "months since ...."
   time!0 = "time"

   nobs = 50

   lat = new((/1, nlev, nobs/), float)
   lat = 1.0e20

   lat!0 = "time"
   lat!1 = "lev"
   lat!2 = "obs"
   lat@units = "degrees_north"
   lat@long_name = "Latitude"

   alt = new((/1, nlev, nobs/), integer)
   alt = -1

   alt!0 = "time"
   alt!1 = "lev"
   alt!2 = "obs"
   alt@units = "Feet"
   alt@long_name = "Flight Altitude"

   rec = new((/1, nlev/), integer)
   rec = 0

   rec!0 = "time"
   rec!1 = "lev"
   rec@units = "None"
   rec@long_name = "Number of PIREP/AIREP Reports"

   dimNames = (/"time", "lev", "obs"/)  
   dimSizes = (/   -1 ,  nlev, nobs /) 
   dimUnlim = (/ True , False, False/) 
   filedimdef(fout,dimNames,dimSizes,dimUnlim)

  ;===================================================================
  ;predefine the the dimensionality of the variables to be written out
  ;Here we are using NCL functions to facilitate defining 
  ;each variable's dimension name(s) and type. 
  ;The following could be replaced with explicit, user defined dimension 
  ;names different from those associated with the variable in memory. 
  ;Say, PS(time,lat,lon) in the NCL script. They could be redefined for the file via: 

   filevardef(fout, "time", typeof(time), getvardims(time)) 
   filevardef(fout, "lev" , typeof(lev) , getvardims(lev))
   filevardef(fout, "flev", typeof(flev), getvardims(flev))
   filevardef(fout, "rec" , typeof(rec) , getvardims(rec))
   filevardef(fout, "lat" , typeof(lat) , getvardims(lat))

   lon = lat
  ;printVarSummary(lon)
  ;return fout
   lon@long_name = "Longitude"
   filevardef(fout, "lon" , typeof(lon) , getvardims(lon))

   filevardef(fout, "alt" , typeof(alt) , getvardims(alt))    

   typ = alt
   typ@units = "None"
   typ@long_name = "Turbulence type"
   typ@description = "The allowed values are: missing-0|CAT-1|CHOP-2|LLWS-3|MWAVE-4"
   filevardef(fout, "typ" , typeof(typ) , getvardims(typ))    

   int = typ
   int@long_name = "Turbulence intensity"
   int@description = "The allowed values are: missing-0|NEG-0|SMTH-LGT-1|LGT-2|LGT-MOD-3|MOD-4|MOD-SEV-5|SEV-6|SEV-EXTM-7|EXTM-8"
   filevardef(fout, "int" , typeof(int) , getvardims(int))    

   GTG=lat
   GTG@units = "None"
   GTG@long_name = "Universal Weather and Aviation GTG 0.0"
   filevardef(fout, "GTG" , typeof(GTG) , getvardims(GTG))    

   EDR = GTG
   EDR@long_name = "Eddy Dissiation Rate"
   filevardef(fout, "EDR" , typeof(EDR) , getvardims(EDR))    

   SIGW = GTG
   SIGW@long_name = "Eddy Dissiation Rate of vertical direction"
   filevardef(fout, "SIGW", typeof(SIGW) , getvardims(SIGW))    

   DTF = GTG
   DTF@long_name = "Diagnostic TKE Function"
   filevardef(fout, "DTF", typeof(DTF) , getvardims(DTF))    

   CCAT = GTG
   CCAT@long_name = "Clarks' Clear Air Turbulence"
   filevardef(fout, "CCAT", typeof(CCAT) , getvardims(CCAT))    

   UBF = GTG
   UBF@long_name = "Un-Balanced Flow"
   filevardef(fout, "UBF", typeof(UBF) , getvardims(UBF))    

   NCSU1 = GTG
   NCSU1@long_name = "North Coralina State University scheme 1"
   filevardef(fout, "NCSU1", typeof(NCSU1) , getvardims(NCSU1))    

   RichardsonNumber = GTG
   RichardsonNumber@long_name = "Richardson Number"
   filevardef(fout, "RichardsonNumber", typeof(RichardsonNumber) , getvardims(RichardsonNumber))    

  ;Frontogenesis = GTG
  ;Frontogenesis@long_name = "Frontogenesis"
  ;filevardef(fout, "Frontogenesis", typeof(Frontogenesis) , getvardims(Frontogenesis))    

  ;EllrodIndex = GTG
  ;EllrodIndex@long_name = "EllrodIndex"
  ;filevardef(fout, "EllrodIndex", typeof(EllrodIndex) , getvardims(EllrodIndex))    

  ;BrownIndex = GTG
  ;BrownIndex@long_name = "Brown Index"
  ;filevardef(fout, "BrownIndex", typeof(BrownIndex) , getvardims(BrownIndex))    

  ;===================================================================
  ;Copy attributes associated with each variable to the file
  ;All attributes associated with each variable will be copied.
  ;====================================================================
   filevarattdef(fout, "time", time)
   filevarattdef(fout, "lev" , lev)
   filevarattdef(fout, "flev", flev)
   filevarattdef(fout, "rec" , rec)
   filevarattdef(fout, "lat" , lat)
   filevarattdef(fout, "lon" , lon)
   filevarattdef(fout, "alt" , alt)
   filevarattdef(fout, "typ" , typ)
   filevarattdef(fout, "int" , int)
   filevarattdef(fout, "GTG" , GTG)
   filevarattdef(fout, "EDR" , EDR)
   filevarattdef(fout, "DTF",  DTF)
   filevarattdef(fout, "UBF",  UBF)
   filevarattdef(fout, "RichardsonNumber", RichardsonNumber)
   filevarattdef(fout, "CCAT", CCAT)
   filevarattdef(fout, "SIGW", SIGW)
   filevarattdef(fout, "NCSU1", NCSU1)
  ;filevarattdef(fout, "Frontogenesis", Frontogenesis)
  ;filevarattdef(fout, "EllrodIndex", EllrodIndex)
  ;filevarattdef(fout, "BrownIndex", BrownIndex)

   define_a_stats_variable("EllrodIndex", fout, GTG)
   define_a_stats_variable("BrownIndex", fout, GTG)

  ;===================================================================
  ;explicitly exit file definition mode. **NOT REQUIRED**
  ;===================================================================
   setfileoption(fout,"DefineMode",False)

   counter = 0
   counter!0 = "ncl_scalar"

   max_obs = nobs
   max_obs!0 = "ncl_scalar"

   fout->counter = counter
   fout->max_obs = max_obs

   fout->lev = (/lev/)
   fout->flev = (/flev/)

   delete(fout)
end

;gen_turb_stats_file("pirep_stats.nc")

