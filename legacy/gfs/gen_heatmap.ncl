;--------------------------------------------------------------------
undef("gen_heatmap")
procedure gen_heatmap(flnm:string)
begin
   system("rm -f " + flnm)  ; remove if exists
   fout = addfile(flnm, "c")     ; open output file

  ;--------------------------------------------------------------------
  ;explicitly declare file definition mode. Improve efficiency.
   setfileoption(fout,"DefineMode",True)

  ;--------------------------------------------------------------------
  ;create global attributes of the file
   fAtt               = True            ; assign file attributes
   fAtt@title         = "TOD heat map"
   fAtt@source_file   = "TOD browering record"
   fAtt@creation_date = systemfunc ("date")  
   fileattdef(fout, fAtt)

  ;--------------------------------------------------------------------
  ;typedef enum
  ;{
  ;   index_of_tx = 0,
  ;   index_of_ty,
  ;   index_of_tz,
  ;   index_of_flight_level,
  ;   index_of_forecast_hour,
  ;   index_of_product,
  ;   index_of_issue_time,
  ;   number_of_ngwx_requests
  ;} request_index_t;
  ;--------------------------------------------------------------------
   nrec = 6
   ntim = 1

   rec = ispan(0, nrec-1, 1)
   rec@units = "Request"
   rec@long_name = "A Brower Request, Tile: (x,y,z), FL, FC, PN, IT"
   rec!0 = "rec"

   time = 1451606400
   time@long_name = "Epoch Seconds minus BASE_TIMESTAMP"
   time@units     = "seconds since 1970-01-01 00:00:00"
   time@BASE_TIMESTAMP = 1451606400
   time!0 = "time"

   dimNames = (/"time", "rec" /)
   dimSizes = (/   -1 ,  nrec /)
   dimUnlim = (/  True, False /)
   filedimdef(fout,dimNames,dimSizes,dimUnlim)

  ;===================================================================
  ;predefine the the dimensionality of the variables to be written out
  ;Here we are using NCL functions to facilitate defining 
  ;each variable's dimension name(s) and type. 
  ;The following could be replaced with explicit, user defined dimension 
  ;names different from those associated with the variable in memory. 
  ;Say, PS(time,lat,lon) in the NCL script. They could be redefined for the file via: 

   filevardef(fout, "time", typeof(time), getvardims(time)) 
   filevardef(fout, "rec", typeof(rec), getvardims(rec))

   hit = new((/ntim, nrec/), integer)
   hit = -1

   hit!0 = "time"
   hit!1 = "rec"
   hit@units = "None"
   hit@long_name = "One Browser Request"
   filevardef(fout, "hit", typeof(hit), getvardims(hit))    

  ;===================================================================
  ;Copy attributes associated with each variable to the file
  ;All attributes associated with each variable will be copied.
  ;====================================================================
   filevarattdef(fout, "time", time)
   filevarattdef(fout, "rec", rec)
   filevarattdef(fout, "hit", hit)

  ;===================================================================
  ;explicitly exit file definition mode. **NOT REQUIRED**
  ;===================================================================
   setfileoption(fout,"DefineMode",False)

   counter = 0
   counter!0 = "ncl_scalar"

   fout->counter = counter

  ;fout->time = (/time/)
   fout->rec = (/rec/)

   delete(fout)
end

;--------------------------------------------------------------------
undef("save_processed_requests")
procedure save_processed_requests(flnm:string)
local procd_reqs, dmszs, numb_procd_requests, nrec, time, rec
begin
   if(.not. fileexists(flnm)) then
      gen_heatmap(flnm)
   end if

   procd_reqs = get_processed_requests()

   dmszs = dimsizes(procd_reqs)

   numb_procd_requests = dmszs(0)
   nrec = dmszs(1) - 1

   if(numb_procd_requests .eq. 1) then
      if(procd_reqs(0,0) .lt. 0) then
         return
      end if
   end if

   fout = addfile(flnm, "w")     ; open output file

   nr_start = fout->counter
   nr_end = nr_start + numb_procd_requests - 1

   time = procd_reqs(:, nrec)
   printVarSummary(time)
   
   rec = procd_reqs(:, 0:nrec-1)
   
   fout->time(nr_start:nr_end) = (/time/)
   fout->hit(nr_start:nr_end, :) = (/rec/)

   counter = nr_start + numb_procd_requests
   fout->counter = counter

   delete(fout)

   delete([/procd_reqs, dmszs, numb_procd_requests, nrec, time, rec/])
end

;gen_heatmap("heat_map.nc")

