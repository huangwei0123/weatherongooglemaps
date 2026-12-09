;-------------------------------------------------------------------------
 undef("get_timestamp")
 function get_timestamp()
 begin
    date_str = systemfunc("date -u '+%Y-%m-%d_%H'")
    ymdh   = str_split(date_str, "/-:_.")
   ;print("ymdh = " + ymdh)
    year   = toint(ymdh(0))
    month  = toint(ymdh(1))
    day    = toint(ymdh(2))
    g_hour = toint(ymdh(3))
   ;The nearest 6 hours.
    hour   = 6 * (g_hour / 6)
    minute = 0
    second = 0

   ;print("year  = " + year)
   ;print("month = " + month)
   ;print("day   = " + day)
   ;print("hour  = " + hour)

    units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                 ; do NOT use "months since ...."

    timestamp = cd_inv_calendar(year,month,day,hour,minute,second,units,0)

   ;Minus 6 hours if g_hour - hour <= 2.
    if((g_hour - hour) .le. 2) then
       timestamp = timestamp - 21600
    end if

    return timestamp
 end

;-------------------------------------------------------------------------
 undef("datestring2timestamp")
 function datestring2timestamp(date_str:string)
 begin
    date_map = (/4,2,2,2/)
    ymdh  = str_split_by_length(date_str, date_map)
   ;print("ymdh = " + ymdh)
    year  = toint(ymdh(0))
    month = toint(ymdh(1))
    day   = toint(ymdh(2))
    hour  = toint(ymdh(3))
    minute = 0
    second = 0

   ;print("year  = " + year)
   ;print("month = " + month)
   ;print("day   = " + day)
   ;print("hour  = " + hour)

    units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                 ; do NOT use "months since ...."

    timestamp = cd_inv_calendar(year,month,day,hour,minute,second,units,0)

    return timestamp
 end

;-------------------------------------------------------------------------
 undef("get_time_str")
 function get_time_str()
 begin
    timestamp = get_timestamp()
    time_str = tostring(toint64(timestamp))
    return time_str
 end

;-------------------------------------------------------------------------
 undef("get_start_date")
 function get_start_date()
 begin
    s = get_timestamp()

    utc_date = cd_calendar(s, 0)

    year   = toint(utc_date(0, 0))
    month  = toint(utc_date(0, 1))
    day    = toint(utc_date(0, 2))
    hour   = toint(utc_date(0, 3))
   ;hour   = toint(utc_date(0, 3)) - 6
    minute = toint(utc_date(0, 4))
    second = toint(utc_date(0, 5))

    start_date = sprinti("%0.4i", year) + "-" + sprinti("%0.2i", month) + "-" \
               + sprinti("%0.2i", day)  + "_" + sprinti("%0.2i", hour) + ":" \
               + sprinti("%0.2i", minute)  + ":" + sprinti("%0.2i", second)
    return start_date
 end

;-------------------------------------------------------------------------
 undef("get_date_str")
 function get_date_str(ts:string)
 begin
    st = todouble(ts)
    st@units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                    ; do NOT use "months since ...."
    utc_date = cd_calendar(st, 0)

    year   = toint(utc_date(0, 0))
    month  = toint(utc_date(0, 1))
    day    = toint(utc_date(0, 2))
    hour   = toint(utc_date(0, 3))

    date_str = sprinti("%0.4i", year) + sprinti("%0.2i", month) \
             + sprinti("%0.2i", day)  + sprinti("%0.2i", hour)
    return date_str
 end

;-------------------------------------------------------------------------
 undef("timestamp_2_date_str")
 function timestamp_2_date_str(ts:int64, fcst_hour:integer)
 begin
    st = todouble(ts)
    st@units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                    ; do NOT use "months since ...."

    st = st - 3600.0*fcst_hour

    utc_date = cd_calendar(st, 0)

    year   = toint(utc_date(0, 0))
    month  = toint(utc_date(0, 1))
    day    = toint(utc_date(0, 2))
    hour   = toint(utc_date(0, 3))

    date_str = sprinti("%0.4i", year) + sprinti("%0.2i", month) \
             + sprinti("%0.2i", day)  + sprinti("%0.2i", hour)
    return date_str
 end

;-------------------------------------------------------------------------
 undef("get_date_str_of_hours_before")
 function get_date_str_of_hours_before(ts:string, hour_intv:integer)
 begin
    st = todouble(ts)
    st = st - 3600 * hour_intv
    st@units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                    ; do NOT use "months since ...."
    
    utc_date = cd_calendar(st, 0)

    year   = toint(utc_date(0, 0))
    month  = toint(utc_date(0, 1))
    day    = toint(utc_date(0, 2))
    hour   = toint(utc_date(0, 3))

    date_str = sprinti("%0.4i", year) + sprinti("%0.2i", month) \
             + sprinti("%0.2i", day)  + sprinti("%0.2i", hour)
    return date_str
 end

;-------------------------------------------------------------------------
 undef("get_date_array")
 function get_date_array(ts:string)
 begin
    st = todouble(ts)
    st@units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                    ; do NOT use "months since ...."
    utc_date = cd_calendar(st, 0)

    date_array = toint(utc_date(0, 0:3))

    return date_array
 end

;-------------------------------------------------------------------------
 undef("get_valid_stamp")
 function get_valid_stamp()
 begin
    timestamp = get_timestamp()
   ;timestamp = timestamp + 21600
    return timestamp
 end

;-------------------------------------------------------------------------
 undef("get_epoch_time_str")
 function get_epoch_time_str(start_date:string)
 begin
    ymdh   = str_split(start_date, "/-:_.")
   ;print("ymdh = " + ymdh)
    year   = toint(ymdh(0))
    month  = toint(ymdh(1))
    day    = toint(ymdh(2))
    hour   = toint(ymdh(3))
    minute = toint(ymdh(4))
    second = toint(ymdh(5))

   ;print("year  = " + year)
   ;print("month = " + month)
   ;print("day   = " + day)
   ;print("hour  = " + hour)

    units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                 ; do NOT use "months since ...."

    epoch_time_str = cd_inv_calendar(year,month,day,hour,minute,second,units,0)

    return epoch_time_str
 end

;-------------------------------------------------------------------------
 undef("get_fcst_date_string")
 function get_fcst_date_string(start_date:string, fcHour:integer)
 begin
    s = get_epoch_time_str(start_date)

   ;add fcHour
    s = s + fcHour*3600

    utc_date = cd_calendar(s, 0)

   ;print(utc_date)

   ;print("year:   " + utc_date(0, 0))
   ;print("month:  " + utc_date(0, 1))
   ;print("day:    " + utc_date(0, 2))
   ;print("hour:   " + utc_date(0, 3))
   ;print("minute: " + utc_date(0, 4))
   ;print("secnd:  " + utc_date(0, 5))

    year   = toint(utc_date(0, 0))
    month  = toint(utc_date(0, 1))
    day    = toint(utc_date(0, 2))
    hour   = toint(utc_date(0, 3))
    minute = toint(utc_date(0, 4))
    second = toint(utc_date(0, 5))

    fcst = sprinti("%0.4i", year) + "-" + sprinti("%0.2i", month) + "-" \
         + sprinti("%0.2i", day)  + "_" + sprinti("%0.2i", hour) + "." \
         + sprinti("%0.2i", minute)  + "." + sprinti("%0.2i", second)
    return fcst
 end

;-------------------------------------------------------------------------
 undef("get_flight_level_without_name")
 function get_flight_level_without_name()
 begin
    fl_name := (/"/FL40/", "/FL100/", "/FL180/", "/FL240/", \
                "/FL300/", "/FL340/", "/FL390/", "/FL450/"/)
   ;fl_pres = (/   "850",     "700",     "500",    "400", \
   ;               "300",     "250",     "200",    "150"/)

    return fl_name
 end

;-------------------------------------------------------------------------
 undef("get_flight_level_pressure")
 function get_flight_level_pressure()
 begin
    fl_pres = (/   850,     700,     500,    400, \
                   300,     250,     200,    150/)
    return fl_pres
 end

;-------------------------------------------------------------------------
 undef("update_keys")
 procedure  update_keys(web_dir:string, productName:string)
 begin
    turb_dir = "/opt/ngwx/published-tiles/turbulence_tile"
    keys = (/"eKeys-flightLevel.json",  "eKeys-issue_time.json", "eKeys-validtimes.json", \
             "eKeys-forecastHour.json", "eKeys.json",            "eKeys-zoomLevel.json"/)

    nkeys = dimsizes(keys)
    do key = 0, nkeys - 1
       src_file = turb_dir + "/" + keys(key)
       tar_file =  web_dir + "/" + keys(key)
      ;system("mkdir -p " + web_dir)
       system("sed -e 's/turbulence/" + productName + "/g' " + src_file + " > /tmp/sedfile4gfs2.tmp" )
       system("sed -e 's/wind/" + productName + "/g' " + "/tmp/sedfile4gfs2.tmp > " + tar_file)
    end do
 end

;-------------------------------------------------------------------------
 undef("remove_old_tiles")
 procedure remove_old_tiles(time_str:string, web_dir:string)
 begin
    old_time_str = tostring(toint64(time_str) - 43200)
    print("Commnad to remove old directory:")
    do zl = 2, 5
       oldDir =  web_dir + "/z_" + zl + "/t_" + old_time_str
      ;system("rm -rf " + oldDir)
       print("rm -rf " + oldDir)
       oldDir =  web_dir + "/z_" + zl + "/vt_" + old_time_str
      ;system("rm -rf " + oldDir)
       print("rm -rf " + oldDir)
    end do
 end

;-------------------------------------------------------------------------
 undef("datestr2timestamp")
 function datestr2timestamp(date_str:string)
 begin
    ymdh_map = (/4,2,2,2/)
    ymdh = str_split_by_length(date_str, ymdh_map)
   ;print("ymdh = " + ymdh)
    year   = toint(ymdh(0))
    month  = toint(ymdh(1))
    day    = toint(ymdh(2))
    hour   = toint(ymdh(3))
    minute = 0
    second = 0

   ;print("year  = " + year)
   ;print("month = " + month)
   ;print("day   = " + day)
   ;print("hour  = " + hour)

    units  = "seconds since 1970-01-01 00:00:00" ; "seconds/hours/days since ...."
                                                 ; do NOT use "months since ...."

    timestamp = cd_inv_calendar(year,month,day,hour,minute,second,units,0)

    return timestamp
 end

