;--------------------------------------------------------------------
undef("write_float_obs")
procedure write_float_obs(vname:string, fobs:float, obs:float, nobs:integer, \
                          ntim:integer, nlev:integer, statsFile:file)
begin
   fobs = fobs@_FillValue

   if(nobs .gt. 0) then
      fobs(0:nobs-1) = obs(0:nobs-1)
   end if

  ;print("vname: " + vname)
  ;print("fobs: " + fobs)

   statsFile->$vname$(ntim, nlev, :) = (/fobs/)
end

;--------------------------------------------------------------------
undef("write_integer_obs")
procedure write_integer_obs(vname:string, iobs:integer, obs:integer, nobs:integer, \
                            ntim:integer, nlev:integer, statsFile:file)
begin
   iobs = iobs@_FillValue

   if(nobs .gt. 0) then
      iobs(0:nobs-1) = obs(0:nobs-1)
   end if

  ;print("vname: " + vname)

   statsFile->$vname$(ntim, nlev, :) = (/iobs/)
end

;--------------------------------------------------------------------
; typ@description = "The allowed values are: missing-0|CAT-1|CHOP-2|LLWS-3|MWAVE-4"
undef("pirep_typ2int")
procedure pirep_typ2int(iobs:integer, obs:string, nobs:integer)
begin
   iobs = iobs@_FillValue

   if(nobs .gt. 0) then
      do n = 0, nobs - 1
         if(ismissing(obs(n))) then
            iobs(n) = 0
         else
            if(obs(n) .eq. "CAT") then
               iobs(n) = 1
            end if
            if(obs(n) .eq. "CHOP") then
               iobs(n) = 2
            end if
            if(obs(n) .eq. "LLWS") then
               iobs(n) = 3
            end if
            if(obs(n) .eq. "MWAVE") then
               iobs(n) = 4
            end if
         end if
      end do
   end if
end

;--------------------------------------------------------------------
; nt@description = "The allowed values are:
;	missing-0|NEG-0|SMTH-LGT-1|LGT-2|LGT-MOD-3|MOD-4|MOD-SEV-5|SEV-6|SEV-EXTM-7|EXTM-8"
undef("pirep_intensity2int")
procedure pirep_intensity2int(iobs:integer, obs:string, nobs:integer)
begin
   iobs = iobs@_FillValue

   if(nobs .gt. 0) then
      do n = 0, nobs - 1
         if(ismissing(obs(n))) then
            iobs(n) = 0
         else
            iobs(n) = 9

            if(obs(n) .eq. "NEG") then
               iobs(n) = 0
            end if
            if(obs(n) .eq. "SMTH-LGT") then
               iobs(n) = 1
            end if
            if(obs(n) .eq. "LGT") then
               iobs(n) = 2
            end if
            if(obs(n) .eq. "LGT-MOD") then
               iobs(n) = 3
            end if
            if(obs(n) .eq. "MOD") then
               iobs(n) = 4
            end if
            if(obs(n) .eq. "MOD-SEV") then
               iobs(n) = 5
            end if
            if(obs(n) .eq. "SEV") then
               iobs(n) = 6
            end if
            if(obs(n) .eq. "SEV-EXTM") then
               iobs(n) = 7
            end if
            if(obs(n) .eq. "EXTM") then
               iobs(n) = 8
            end if
         end if
      end do
   end if
end

;--------------------------------------------------------------------
undef("write_string_obs")
procedure write_string_obs(vname:string, iobs:integer, obs:string, nobs:integer, \
                           ntim:integer, nlev:integer, statsFile:file)
begin
   iobs = iobs@_FillValue

   if(vname .eq. "typ") then
      pirep_typ2int(iobs, obs, nobs)
   end if

   if(vname .eq. "int") then
      pirep_intensity2int(iobs, obs, nobs)
   end if

   statsFile->$vname$(ntim, nlev, :) = (/iobs/)
end

;--------------------------------------------------------------------
undef("put_pirep_obs")
procedure put_pirep_obs(nobs:integer, statsFile:file)
begin
  ;--------------------------------------------------------------------

   max_obs = nobs@max_obs
   counter = nobs@counter
   
   lev = nobs@lev
   nsel = (/nobs/)

   if(nsel .gt. max_obs) then
      nsel = max_obs
   end if

   iobs = new((/max_obs/), integer)
   iobs@_FillValue = -2147483647

   fobs = new((/max_obs/), float)
   fobs@_FillValue = 9.96921e+36

  ;--------------------------------------------------------------------
   statsFile->rec(counter, lev) = (/nsel/)

   write_float_obs("lat", fobs, nobs@lat, nsel, counter, lev, statsFile)
   write_float_obs("lon", fobs, nobs@lon, nsel, counter, lev, statsFile)

   write_integer_obs("alt", iobs, nobs@alt, nsel, counter, lev, statsFile)
   write_string_obs("typ", iobs, nobs@typ, nsel, counter, lev, statsFile)
   write_string_obs("int", iobs, nobs@int, nsel, counter, lev, statsFile)
end

;--------------------------------------------------------------------
undef("put_pirep_fcst")
procedure put_pirep_fcst(nobs:integer, statsFile:file, \
                         vname:string, fcst:float, max_obs:integer)
begin
  ;--------------------------------------------------------------------
   counter = nobs@counter

   lev = nobs@lev
   nsel = (/nobs/)

  ;max_obs = nobs@max_obs
  ;if(nsel .gt. max_obs) then
  ;   nsel = max_obs
  ;end if

   fobs = new((/max_obs/), float)
   fobs@_FillValue = 9.96921e+36

   write_float_obs(vname, fobs, fcst, nsel, counter, lev, statsFile)
end

;-----------------------------------------------------------------------------
undef("get_pirep_int")
function get_pirep_int(nobs)
begin
   int_index = (/"NEG", "SMTH-LGT", "LGT", "LGT-MOD", "MOD", \
                 "MOD-SEV", "SEV", "SEV-EXTM", "EXTM"/)

   nidx = dimsizes(int_index)

   int = new((/nobs/), integer)

   do n = 0, nobs - 1
      int(n) = 0

      if(ismissing(nobs@int(n))) then
         continue
      end if

      do i = 0, nidx - 1
         if(nobs@int(n) .eq. int_index(i)) then
            int(n) = i
            break
         end if
      end do
   end do

   return int
end

;-----------------------------------------------------------------------------
undef("record_pirep_stats")
procedure record_pirep_stats(gfsFile:file, pirep_flnm:string, 
                             pirep_stats_flnm:string, datestamp:double)
local nobs, statsFile, fp_list, fh_list, numlvl, nobs, otime, \
      productList, nprds, var3d, var, vfcst, nsel
begin
   nobs = get_pirep(pirep_flnm)

   statsFile = addfile(pirep_stats_flnm, "w")
   counter = statsFile->counter
   max_obs = statsFile->max_obs

   fp_list = get_fp_list()
   fh_list = get_fh_list()

   numlvl = dimsizes(fh_list)

   nobs@max_obs = max_obs
   nobs@counter = counter

   otime = datestamp + 21600.0d

   statsFile->time(counter) = (/otime/)

  ;productList = (/"HSF4wind", "VSF4wind", "HSF4rh", "VSF4rh", \
  ;
   productList = (/"GTG", "EDR", "SIGW", "DTF", \
                   "CCAT", "EllrodIndex", "NCSU1", "UBF", \
                   "BrownIndex", "RichardsonNumber"/)

   nprds = dimsizes(productList)

   do n = 0, nprds - 1
      productName = productList(n)
      var3d = gfsFile->$productName$(0,:,:,:)

      do lev = 0, numlvl - 1
        ;print("flight level: " + 100*fh_list(lev))
         flPressure = fp_list(lev)

         nsel := get_pirep_at_flight_level(nobs, lev)

         nsel@lev = lev
         nsel@max_obs = max_obs
         nsel@counter = counter

         if(nsel .lt. 1) then
            continue
         end if

         if(nsel .gt. max_obs) then
            nsel = max_obs
         end if

         if(ismissing(nsel)) then
            nsel = 0
         end if

         put_pirep_obs(nsel, statsFile)

         var = var3d(lev, :, :)

         vfcst := get_interp_value(var&lon, var&lat, nsel@lat, nsel@lon, var)
         vfcst = 8.0 * vfcst

        ;print(vfcst)

         put_pirep_fcst(nsel, statsFile, productName, vfcst, max_obs)
      end do
   end do

   counter = counter + 1
   statsFile->counter = counter

   delete([/nobs, statsFile, fp_list, fh_list, numlvl, nobs, otime, \
      productList, nprds, var3d, var, vfcst, nsel/])
end

;--------------------------------------------------------------------
undef("get_turb_total_obs")
function get_turb_total_obs(rec:integer)
begin
   dims = dimsizes(rec)
   ntims = dims(0)
   nlevs = dims(1)

  ;print("ntims = " + ntims + ", nlevs = " + nlevs)

   total_obs = new((/nlevs/), integer)

   total_obs = 0

   do j = 0, ntims - 1
   do i = 0, nlevs - 1
     ;print("j = " + j + ", i = " + i + ", rec(j,i) = " + rec(j,i))

      if(ismissing(rec(j,i))) then
         continue
      end if

      total_obs(i) = total_obs(i) + rec(j, i)
   end do
   end do

   return total_obs
end

;--------------------------------------------------------------------
undef("get_turb_score")
function get_turb_score(fcst:float, obs:integer, rec:integer)
begin
   dims = dimsizes(rec)
   ntims = dims(0)
   nlevs = dims(1)

  ;print("ntims = " + ntims + ", nlevs = " + nlevs)

   score = new((/nlevs/), integer)

   score = 0
   total_obs = 0

   do j = 0, ntims - 1
   do i = 0, nlevs - 1
     ;print("j = " + j + ", i = " + i + ", rec(j,i) = " + rec(j,i))

      if(ismissing(rec(j,i))) then
         continue
      end if

      nobs = rec(j, i)

      do n = 0, nobs - 1
         diff = abs(fcst(j,i,n) - obs(j,i,n))
         if(diff .lt. 0.25) then
            score(i) = score(i) + 10
         else
            if(diff .lt. 0.5) then
               score(i) = score(i) + 9
            else
               score(i) = score(i) + 8 - toint(diff)
            end if
         end if
      end do
   end do
   end do

   return score
end

;--------------------------------------------------------------------
undef("read_pirep_stats")
procedure read_pirep_stats(pirep_stats_flnm:string)
begin
   statsFile = addfile(pirep_stats_flnm, "r")

   int_index = (/"NEG", "SMTH-LGT", "LGT", "LGT-MOD", "MOD", \
                 "MOD-SEV", "SEV", "SEV-EXTM", "EXTM"/)
   nidx = dimsizes(int_index)

  ;--------------------------------------------------------------------
   rec = statsFile->rec
   lat = statsFile->lat
   lon = statsFile->lon
   alt = statsFile->alt
   typ = statsFile->typ
   int = statsFile->int

   counter = statsFile->counter

   time = statsFile->time
   dims = dimsizes(rec)
   ntims = dims(0)
   nlevs = dims(1)

  ;print(rec)
   printVarSummary(rec)

   productList = (/"GTG", "EDR", "SIGW", "DTF", \
                   "CCAT", "EllrodIndex", "NCSU1", "UBF", \
                   "BrownIndex", "Ri"/)

   nprds = dimsizes(productList)

   score = new((/nprds, nlevs/), integer)
   avg_score = new((/nprds, nlevs/), float)
   score_strs = new((/nlevs/), string)
   above_list = new((/nlevs/), string)
   below_list = new((/nlevs/), string)

   above_list = "Above:"
   below_list = "Below:"

   nmobs = get_turb_total_obs(rec)

   do n = 0, nprds - 1
      productName = productList(n)
      var = statsFile->$productName$
     ;printVarSummary(var)
      score(n, :) = get_turb_score(var, int, rec)
      print("")
      print("productName: " + productName)
      do i = 0, nlevs - 1
         if(nmobs(i) .gt. 0) then
            avg_score(n,i) = tofloat(score(n, i)) / nmobs(i)
         else
            avg_score(n,i) = -1.0
         end if

         score_strs(i) = "Level " + sprinti("%2d", i) \
                       + ", num obs = " + sprinti("%6d", nmobs(i)) \
                       + ", total score: " + sprinti("%6d", score(n, i)) \
                       + ", average score: "+ sprintf("%6.4f", avg_score(n,i))

         if(n .gt. 0) then
            if(avg_score(n,i) .ge. avg_score(0,i)) then
               above_list(i) = above_list(i) + " " + productName
            else
               below_list(i) = below_list(i) + " " + productName
            end if
         end if
      end do

      print(" " + score_strs)
   end do

   print("")
   print("")
   print("above_list = " + above_list)

   print("")
   print("")
   print("below_list = " + below_list)
end

