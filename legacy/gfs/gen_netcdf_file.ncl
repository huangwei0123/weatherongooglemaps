;--------------------------------------------------------------------
undef("define_a_variable")
procedure define_a_variable(vname:string, nc_file:file, basevar:float)
begin
   var = basevar
   var@long_name = vname
   filevardef(nc_file, vname, typeof(var) , getvardims(var))

   filevarattdef(nc_file, vname, var)
end

;--------------------------------------------------------------------
undef("define_4d_variable")
procedure define_4d_variable(vname:string, basevar:float, nc_file:file, \
                             time:integer, lev:integer, lat:float, lon:float, opt:logical)
begin
   var = basevar

   var!0 = "time"
   var!1 = "lev"
   var!2 = "lat"
   var!3 = "lon"
   var&time = time
   var&lev = lev
   var&lat = lat
   var&lon = lon

   filevardef(nc_file, vname, typeof(var), getvardims(var))
   filevarattdef(nc_file, vname, opt)

  ;vardims = getvardims(var)
  ;chunkSizes = vardims
  ;chunkSizes(0) = 1
  ;chunkSizes(1) = 1
  ;chunkSizes(2) = (chunkSizes(2)+1)/8
  ;chunkSizes(3) = (chunkSizes(3)+1)/8

  ;filevardef(nc_file, vname, typeof(var), vardims)
  ;filevarattdef(nc_file, vname, opt)
  ;filevarchunkdef(nc_file, vname, chunkSizes)
  ;filevarcompressleveldef(nc_file, vname, 2)
end

;--------------------------------------------------------------------
undef("define_4d_icing")
procedure define_4d_icing(vname:string, basevar:float, nc_file:file, \
                          time:integer, icing_lev:integer, lat:float, lon:float, opt:logical)
begin
   var = basevar

   var!0 = "time"
   var!1 = "icing_lev"
   var!2 = "lat"
   var!3 = "lon"
   var&time = time
   var&icing_lev = icing_lev
   var&lat = lat
   var&lon = lon

   filevardef(nc_file, vname, typeof(var), getvardims(var))
   filevarattdef(nc_file, vname, opt)

  ;vardims = getvardims(var)
  ;chunkSizes = vardims
  ;chunkSizes(0) = 1
  ;chunkSizes(1) = 1
  ;chunkSizes(2) = (chunkSizes(2)+1)/8
  ;chunkSizes(3) = (chunkSizes(3)+1)/8

  ;filevardef(nc_file, vname, typeof(var), vardims)
  ;filevarattdef(nc_file, vname, opt)
  ;filevarchunkdef(nc_file, vname, chunkSizes)
  ;filevarcompressleveldef(nc_file, vname, 2)
end

;--------------------------------------------------------------------
undef("define_3d_variable")
procedure define_3d_variable(vname:string, basevar:float, nc_file:file, \
                             time:integer, lat:float, lon:float, opt:logical)
begin
   var = basevar

   var!0 = "time"
   var!1 = "lat"
   var!2 = "lon"
   var&time = time
   var&lat = lat
   var&lon = lon

   filevardef(nc_file, vname, typeof(var), getvardims(var))
   filevarattdef(nc_file, vname, opt)

  ;vardims = getvardims(var)
  ;chunkSizes = vardims
  ;chunkSizes(0) = 1
  ;chunkSizes(1) = (chunkSizes(1)+1)/8
  ;chunkSizes(2) = (chunkSizes(2)+1)/8

  ;filevardef(nc_file, vname, typeof(var), vardims)
  ;filevarattdef(nc_file, vname, opt)
  ;filevarchunkdef(nc_file, vname, chunkSizes)
  ;filevarcompressleveldef(nc_file, vname, 2)
end

;--------------------------------------------------------------------
undef("create_netcdf_file")
procedure create_netcdf_file(global_opt:logical)
local gfs_file, nc_file, lat_0, lon_0, prs, gfs_u, initial_time, \
      mdyHM, lat, lon, nlat, nlon
begin
   gfs_file = addfile(global_opt@curr_flnm, "r")

   lat_0 = gfs_file->lat_0
   lon_0 = gfs_file->lon_0
   prs = gfs_file->lv_ISBL0

   gfs_u = gfs_file->UGRD_P0_L100_GLL0

  ;printVarSummary(gfs_u)

   initial_time = gfs_u@initial_time
   mdyHM = toint(str_split(initial_time, "/ (:)"))

  ;print("mdyHM = " + mdyHM)

  ;(0)     mdyHM = 06
  ;(1)     mdyHM = 14
  ;(2)     mdyHM = 2016
  ;(3)     mdyHM = 12
  ;(4)     mdyHM = 00

   nc_flnm = global_opt@data_dir + "/gfs." \
           + sprinti("%4.4d", mdyHM(2)) \
           + sprinti("%2.2d", mdyHM(0)) \
           + sprinti("%2.2d", mdyHM(1)) \
           + sprinti("%2.2d", mdyHM(3)) + ".nc"
   print("nc_flnm: " + nc_flnm)
   global_opt@nc_flnm = nc_flnm

   system("rm -f " + nc_flnm)  ; remove if exists

  ;Use advanced file structure
   setfileoption("nc", "FileStructure", "Advanced")
  ;Create NetCDF4 format:
   setfileoption("nc", "Format", "NetCDF4")
  ;setfileoption("nc", "Format", "NetCDF4Classic")
   setfileoption("nc", "CompressionLevel", 2)

   nc_file = addfile(nc_flnm, "c")

   lat = lat_0(::-1)
   lon = lonFlip(lon_0)
   lon = where(lon .ge.180.0, lon - 360.0, lon)

   nlat = dimsizes(lat)
   nlon = dimsizes(lon)

  ;lat@units = "degree_north"
  ;lat@long_name = "Latitude"
   lat!0 = "lat"

  ;lon@units = "degree_east"
  ;lon@long_name = "Longitude"
   lon!0 = "lon"

  ;print(lon)
  ;print(lat)

  ;--------------------------------------------------------------------
  ;explicitly declare file definition mode. Improve efficiency.
   setfileoption(nc_file,"DefineMode",True)

  ;--------------------------------------------------------------------
  ;create global attributes of the file
   fAtt                     = True            ; assign file attributes
   fAtt@title               = "NetCDF file for GFS data"
   fAtt@source_file         = "http://www.ftp.ncep.noaa.gov/data/nccf/com/gfs/prod"
   fAtt@creation_date       = systemfunc ("date")  
   fAtt@initial_time        = gfs_u@initial_time
   fAtt@forecast_time_units = gfs_u@forecast_time_units
   fAtt@level_type          = gfs_u@level_type
   fAtt@grid_type           = gfs_u@grid_type
   fAtt@production_status   = gfs_u@production_status
   fAtt@center              = gfs_u@center

   fileattdef(nc_file, fAtt)

  ;--------------------------------------------------------------------
   fp_list = (/1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100/)
   fh_list = (/   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530/)

   icing_lev = (/1000, 850, 700, 500, 400, 300/)
   icing_fh  = (/   0,  40, 100, 140, 180, 240/)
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

   icing_lev = 100 * icing_lev
   icing_lev@units = "Pa"
   icing_lev@long_name = "Pressure"
   icing_lev!0 = "icing_lev"

   nilev = dimsizes(icing_lev)

   icing_fh = 100 * icing_fh
   icing_fh@units = "Feet"
   icing_fh@long_name = "Flight Level"
   icing_fh!0 = "icing_lev"

   ntim = 1
   time = 6
   time@long_name = "Forecast Time"
   time@units     = "Hours"
   time@start_time = "2016_06_10:00"
   time!0 = "time"

   dimNames = (/"time", "lev", "lat", "lon", "icing_lev"/)
   dimSizes = (/   -1 ,  nlev, nlat,  nlon,   nilev /) 
   dimUnlim = (/ True , False, False, False,  False /) 
   filedimdef(nc_file,dimNames,dimSizes,dimUnlim)

   mtim = 1
   mlat = (nlat+3)/4
   mlon = 1 + nlon/4
   mlev = 1
   milev = 1
   chunkSizes = (/ mtim, mlev, mlat, mlon, milev /)
  ;dimUnlim(0) = False
   filechunkdimdef(nc_file,dimNames,chunkSizes,dimUnlim)

   setfileoption(nc_file,"CompressionLevel", 2)
  ;setfileoption(nc_file,"CacheSize", 3200000)
  ;setfileoption(nc_file,"CacheNelems", 1027)
  ;setfileoption(nc_file,"CachePreemption", 0.25)

  ;===================================================================
  ;predefine the the dimensionality of the variables to be written out
  ;Here we are using NCL functions to facilitate defining 
  ;each variable's dimension name(s) and type. 
  ;The following could be replaced with explicit, user defined dimension 
  ;names different from those associated with the variable in memory. 
  ;Say, PS(time,lat,lon) in the NCL script. They could be redefined for the file via: 

   filevardef(nc_file, "time", typeof(time), getvardims(time)) 
   filevardef(nc_file, "lev" , typeof(lev) , getvardims(lev))
   filevardef(nc_file, "lat" , typeof(lat) , getvardims(lat))
   filevardef(nc_file, "lon" , typeof(lon) , getvardims(lon))
   filevardef(nc_file, "flev", typeof(flev), getvardims(flev))

   filevardef(nc_file, "icing_lev", typeof(icing_lev), getvardims(icing_lev))
   filevardef(nc_file, "icing_fh",  typeof(icing_fh),  getvardims(icing_fh))

  ;===================================================================
  ;Copy attributes associated with each variable to the file
  ;All attributes associated with each variable will be copied.
  ;====================================================================
   filevarattdef(nc_file, "time", time)
   filevarattdef(nc_file, "lev" , lev)
   filevarattdef(nc_file, "flev", flev)
   filevarattdef(nc_file, "lat" , lat)
   filevarattdef(nc_file, "lon" , lon)
   filevarattdef(nc_file, "icing_lev" , icing_lev)
   filevarattdef(nc_file, "icing_fh" , icing_fh)

  ;===================================================================
   v3d = new((/ntim, nlat, nlon/), float)

   opt = True
   opt@units = "Inch"
   opt@long_name = "Precipitation"
   opt@description = "6 hours accumulated precipitation"
   define_3d_variable("precip", v3d, nc_file, time, lat, lon, opt)

   opt@units = "Inch"
   opt@long_name = "Convective Precipitation"
   opt@description = "6 hours accumulated Convective precipitation"
   define_3d_variable("convec_precip", v3d, nc_file, time, lat, lon, opt)

   opt@units = "None"
   opt@long_name = "Fog"
   opt@description = "Fog"
   define_3d_variable("fog", v3d, nc_file, time, lat, lon, opt)

   opt@units = "Pa"
   opt@long_name = "Sea Level Pressure"
   opt@description = "Sea Level Pressure"
   define_3d_variable("slp", v3d, nc_file, time, lat, lon, opt)

   delete(v3d)

   icing = new((/ntim, nilev, nlat, nlon/), float)
   opt@units = "None"
   opt@long_name = "Icing severity"
   opt@description = "Icing severity, in catalog of None, light, modrate, and sever"
   define_4d_icing("icing", icing, nc_file, time, icing_lev, lat, lon, opt)

   delete(icing)

   v4d = new((/ntim, nlev, nlat, nlon/), float)

   opt@units = "m/s"
   opt@long_name = "U-component"
   opt@description = "Wind speed along latitude, from west to east"
   define_4d_variable("u", v4d, nc_file, time, lev, lat, lon, opt)

   opt@units = "m/s"
   opt@long_name = "V-component"
   opt@description = "Wind speed along longitude, from south to north"
   define_4d_variable("v", v4d, nc_file, time, lev, lat, lon, opt)

   opt@units = "K"
   opt@long_name = "Temperature"
   opt@description = "Temperature in Kelvin"
   define_4d_variable("t", v4d, nc_file, time, lev, lat, lon, opt)

   opt@units = "m^2/s^2"
   opt@long_name = "Geopotential Height"
   opt@description = "Geopotential Height"
   define_4d_variable("h", v4d, nc_file, time, lev, lat, lon, opt)

   opt@units = "None"
   opt@long_name = "Turbulence"
   opt@description = "Reversed Richardson Number served as turbulence"
   define_4d_variable("turbulence", v4d, nc_file, time, lev, lat, lon, opt)

   delete(opt@description)

   opt@units = "None"
   opt@long_name = "Universal Weather and Aviation GTG 0.0"
   define_4d_variable("GTG", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Eddy Dissiation Rate"
   define_4d_variable("EDR", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Eddy Dissiation Rate of vertical direction"
   define_4d_variable("SIGW", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Diagnostic TKE Function"
   define_4d_variable("DTF", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Clarks' Clear Air Turbulence"
   define_4d_variable("CCAT", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Un-Balanced Flow"
   define_4d_variable("UBF", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "North Coralina State University scheme 1"
   define_4d_variable("NCSU1", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Richardson Number"
   define_4d_variable("RichardsonNumber", v4d, nc_file, time, lev, lat, lon, opt)

  ;opt@long_name = "Frontogenesis"
  ;define_4d_variable("Frontogenesis", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Ellrod Index"
   define_4d_variable("EllrodIndex", v4d, nc_file, time, lev, lat, lon, opt)

   opt@long_name = "Brown Index"
   define_4d_variable("BrownIndex", v4d, nc_file, time, lev, lat, lon, opt)

   delete(v4d)

   nof = 0
   nof!0 = "ncl_scalar"
   filevardef(nc_file, "nof",  typeof(nof),  getvardims(nof))
  ;===================================================================
  ;explicitly exit file definition mode. **NOT REQUIRED**
  ;===================================================================
   setfileoption(nc_file,"DefineMode",False)

   nc_file->nof = (/nof/)

   nc_file->lev = (/lev/)
   nc_file->flev = (/flev/)

   nc_file->icing_lev = (/icing_lev/)
   nc_file->icing_fh = (/icing_fh/)

   nc_file->lat = (/lat/)
   nc_file->lon = (/lon/)

   delete([/time, lev, lat, lon, flev, icing_lev, icing_fh, nof/])
   delete([/nc_file, gfs_file/])
end

;--------------------------------------------------------------------
undef("gen_netcdf_file")
procedure gen_netcdf_file(opt:logical, fcHour:integer)
begin
   opt@fcHour = fcHour
   curr_flnm = opt@data_dir + "/gfs.t" + sprinti("%2.2d", opt@anHour) + "z.pgrb2." \
             + opt@resolution + ".f" + sprinti("%3.3d", opt@fcHour) + ".grb2"
   next_flnm = opt@data_dir + "/gfs.t" + sprinti("%2.2d", opt@anHour + 6) + "z.pgrb2." \
             + opt@resolution + ".f" + sprinti("%3.3d", opt@fcHour + 6) + ".grb2"

   opt@curr_flnm = curr_flnm
   opt@next_flnm = next_flnm

   print("opt@curr_flnm: " + opt@curr_flnm)

   if(fcHour .eq. 0) then
      opt@prev_flnm = curr_flnm

      create_netcdf_file(opt)
   else
      prev_flnm = opt@data_dir + "/gfs.t" + sprinti("%2.2d", opt@anHour) + "z.pgrb2." \
                + opt@resolution + ".f" + sprinti("%3.3d", opt@fcHour-6) + ".grb2"

      opt@prev_flnm = prev_flnm

      print("opt@prev_flnm: " + opt@prev_flnm)
   end if

   put_gfs2netcdf(opt)
end

