;--------------------------------------------------------------------------
undef("plot_tod")
function plot_tod(opt:logical, req:integer, startTime:double)
begin
   if(req(0) .lt. 0) then
      return False
   end if

   pos = process_request(req)

  ;print(pos)

   if(pos .lt. 0) then
      return False
   end if

   opt@tx = req(0)
   opt@ty = req(1)
   opt@zoomLevel   = req(2)
   opt@flPressure  = req(3)
   opt@fcHour      = req(4)
   opt@productName = req2productName(req(5))
   opt@timestamp   = req2timestamp(req(6))

   test = True
   if(test) then
      print("This is for test purpose only!")
      timestamp = get_timestamp() - 21600
      date_str = timestamp_2_date_str(timestamp, opt@fcHour)
      print("date_str = " + date_str)
   else
      date_str = timestamp_2_date_str(opt@timestamp, opt@fcHour)
      print("date_str = " + date_str)
   end if

   opt@timestamp = toint64(datestring2timestamp(date_str))
   opt@ncflnm = opt@data_dir + "/gfs." + date_str + ".nc"

  ;if((prev_opt@productName .ne. opt@productName) .or. \
  ;   (prev_opt@flPressure .ne. opt@flPressure) .or. \
  ;   (prev_opt@zoomLevel .ne. opt@zoomLevel) .or. \
  ;   (prev_opt@ncflnm .ne. opt@ncflnm) .or. \
  ;   (prev_opt@fcHour .ne. opt@fcHour)) then

      print("Data file: " + opt@ncflnm)
      position = "(" + sprinti("%d", opt@tx) + ", " + sprinti("%d", opt@ty) \
               + ", "  + sprinti("%d", opt@zoomLevel) + ")"
      print("plot: " + opt@productName + " at flPressure: " + opt@flPressure \
                     + " fcHour: " + opt@fcHour + " at: " +  position)

  ;   clear_req_record()
  ;   prev_opt = opt
  ;   continue
  ;end if

   if("wind" .eq. opt@productName) then
      print("Wind")
      if(opt@zoomLevel .lt. 6) then
         plot_vector(opt)
      else
         tile_vector(opt)
      end if
   else
      print("opt@productName = " + opt@productName + ", opt@zoomLevel = " + opt@zoomLevel)
 
      if(opt@zoomLevel .lt. 6) then
         plot_scalar(opt)
      else
         tile_scalar(opt)
      end if
   end if

  ;Re-start timing/counting.
   startTime = get_wall_time()

   return True
end

