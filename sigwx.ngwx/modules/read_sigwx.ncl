;Read sigwx data

undef("read_sigwx_data")
function read_sigwx_data(in_flnm:string, timing:logical)
begin
   if(timing) then
      begTime = get_cpu_time()
   end if

   data_strings = asciiread(in_flnm, -1, "string")
  ;print(data_strings)

   nstrs = dimsizes(data_strings)

   contour_strs    = new((/nstrs/), string)
   front_strs      = new((/nstrs/), string)
   symbol_strs     = new((/nstrs/), string)
   thunder_strs    = new((/nstrs/), string)
   thunder_lb_strs = new((/nstrs/), string)
   jet_strs        = new((/nstrs/), string)
   wind_strs       = new((/nstrs/), string)
   area_strs       = new((/nstrs/), string)
   icing_strs      = new((/nstrs/), string)
   turbulence_strs = new((/nstrs/), string)

   num_contours    = 0
   num_fronts      = 0
   num_symbols     = 0
   num_thunders    = 0
   num_thunder_lbs = 0
   num_jets        = 0
   num_winds       = 0
   num_areas       = 0
   num_icings      = 0
   num_turbulences = 0

   do n = 0, nstrs - 1
      info := str_split(data_strings(n), "#")
      info = str_squeeze(info)

      if(info(0) .eq. "TropContour") then
         contour_strs(num_contours) = info(1)
         num_contours = num_contours + 1
         continue
      end if

      if(info(0) .eq. "Contour") then
         contour_strs(num_contours) = info(1)
         num_contours = num_contours + 1
         continue
      end if

      if(info(0) .eq. "FilledArea") then
         area_strs(num_areas) = info(1)
         num_areas = num_areas + 1
         continue
      end if

      if(info(0) .eq. "Icing") then
         icing_strs(num_icings) = info(1)
         num_icings = num_icings + 1
         continue
      end if

      if(info(0) .eq. "Thunder") then
         thunder_strs(num_thunders) = info(1)
         num_thunders = num_thunders + 1
         continue
      end if

      if(info(0) .eq. "Front") then
         front_strs(num_fronts) = info(1)
         num_fronts = num_fronts + 1
         continue
      end if

      if(info(0) .eq. "TxtSymbol") then
         symbol_strs(num_symbols) = info(1)
         num_symbols = num_symbols + 1
         continue
      end if

      if(info(0) .eq. "Turbulence") then
         turbulence_strs(num_turbulences) = info(1)
         num_turbulences = num_turbulences + 1
         continue
      end if

      type = str_get_field(data_strings(n), 2, " ")
      if(type .eq. "jet") then
         jet_strs(num_jets) = info(1)
        ;print("jet_strs(" + num_jets + ") = " + jet_strs(num_jets))
         num_jets = num_jets + 1
      end if

      if(type .eq. "addWind") then
         wind_strs(num_winds) = data_strings(n)
        ;print("wind_strs(" + num_winds + ") = " + wind_strs(num_winds))
         num_winds = num_winds + 1
      end if

      if(type .eq. "thunder") then
         thunder_strs(num_thunders) = info(1)
        ;print("thunder_strs(" + num_thunders + ") = " + thunder_strs(num_thunders))
         num_thunders = num_thunders + 1
      end if

      if(type .eq. "addLabel") then
         thunder_lb_strs(num_thunder_lbs) = data_strings(n)
        ;print("thunder_lb_strs(" + num_thunder_lbs + ") = " + thunder_lb_strs(num_thunder_lbs))
         num_thunder_lbs = num_thunder_lbs + 1
      end if
   end do

   num_processed = num_symbols + num_contours + num_fronts + num_thunders \
                 + num_jets + num_winds + num_turbulences \
                 + num_areas + num_icings + num_thunder_lbs

   print("num_strings     = " + nstrs)
   print("num_symbols     = " + num_symbols)
   print("num_contours    = " + num_contours)
   print("num_fronts      = " + num_fronts)
   print("num_thunders    = " + num_thunders)
   print("num_thunder_lbs = " + num_thunder_lbs)
   print("num_jets        = " + num_jets)
   print("num_winds       = " + num_winds)
   print("num_areas       = " + num_areas)
   print("num_icings      = " + num_icings)
   print("num_turbulences = " + num_turbulences)
   print("num_processed   = " + num_processed)

   if(timing) then
      endTime = get_cpu_time()
      print("Time used for cataloging: " + (endTime - begTime))
   end if

   type_list = [/"TxtSymbol", "Front",    "Contour",     "Turbulence",    "Icing", \
                 "jet",       "wind",     "FilledArea",  "Thunder",       "Thunder_lb"/]
   numb_list = [/ num_symbols, num_fronts, num_contours,  num_turbulences, num_icings, \
                  num_jets,    num_winds,  num_areas,     num_thunders,    num_thunder_lbs/]
   data_list = [/ symbol_strs, front_strs, contour_strs,  turbulence_strs, icing_strs, \
                  jet_strs,    wind_strs,  area_strs,     thunder_strs,    thunder_lb_strs/]

   ListSetType(type_list, "fifo")
   ListSetType(numb_list, "fifo")
   ListSetType(data_list, "fifo")

   if(timing) then
      endTime = get_cpu_time()
      print("Time used for reading/cataloging: " + (endTime - begTime))
   end if

   return [/nstrs, type_list, numb_list, data_list/]
end

