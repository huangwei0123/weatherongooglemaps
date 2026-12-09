undef("get_pirep")
function get_pirep(pirep_flnm:string)
begin
 print("PIREP filename: " + pirep_flnm)

 datastrs = asciiread(pirep_flnm, -1, "string")

;print(datastrs(::50))

 obstypes = str_split(datastrs(0), "|")

 print(obstypes)

 nobstype = dimsizes(obstypes)
 nobs = dimsizes(datastrs) - 1

 obsarray = new((/nobs, nobstype/), string)
 obsarray@_FillValue = "missing"
 obsarray = obsarray@_FillValue

 nvalid = 0
 do n = 1, nobs
   ;print("Obs No. " + n)

    dsarray = str_split(datastrs(n), "|")

    ns = dimsizes(dsarray)

    if(ns .le. nobstype) then
       obsarray(n-1, 0:ns-1) = dsarray(0:ns-1)
    else
       obsarray(n-1, 0:nobstype-1) = dsarray(0:nobstype-1)
    end if

    if((dsarray(9) .ne. "-9") .and. (dsarray(10) .ne. "-9")) then
       obsarray(nvalid, :) = obsarray(n-1, :)
       nvalid = nvalid + 1
       print(dsarray)
    end if
 end do

;         0        1    2      3        4     5    6   7     8    9  10   11   12  13    14    15  16  17   18   19     20  21   22 23
;      time|yyyymmdd|hhmm|   lat|    long|   fl|temp|dir|speed|base|top|type|freq|int|chopq|chopi|mwq|mwi|llws|acid|actype|dup|misc|raw
;1463051400|20160512|1110|-0.300|-153.300|32000| -99| -9|   -9|  -9| -9|  -9|  -9| -9|   -9|   -9| -9| -9|  -9|ANZ1|  UNKN|  1|  80|ANZ1 0018S 15318W 1110 F320 MS34 278/13
 tim = tofloat(obsarray(:, 0))
;ymd = toint(obsarray(:, 1))
;h_m = toint(obsarray(:, 2))
 lat = tofloat(obsarray(:, 3))
 lon = tofloat(obsarray(:, 4))
 fll = tofloat(obsarray(:, 5))
 tem = tofloat(obsarray(:, 6))
 dir = tofloat(obsarray(:, 7))
 spd = tofloat(obsarray(:, 8))
 bas = tofloat(obsarray(:, 9))
 top = tofloat(obsarray(:, 10))
 typ = tofloat(obsarray(:, 11))
 frq = tofloat(obsarray(:, 12))
 int = tofloat(obsarray(:, 13))
 cpq = tofloat(obsarray(:, 14))
 cpi = tofloat(obsarray(:, 15))
 mwq = tofloat(obsarray(:, 16))
 mwi = tofloat(obsarray(:, 17))
 lws = tofloat(obsarray(:, 18))

 acid   = obsarray(:, 19)
 actype = obsarray(:, 20)
 dup    = obsarray(:, 21)
 misc   = obsarray(:, 22)
 raw    = obsarray(:, 23)

 do n = 0, nvalid - 1
    print("No. " + n + ": (" + lat(n) + ", " + lon(n) + "): FL " + fll(n) + ", temp: " + tem(n) \
        + ", dir: " + dir(n) + ", spd: " + spd(n) + ", base: " + bas(n) + ", top: " + top(n) \
        + ", type: " + typ(n))
 end do

 return nvalid
end

