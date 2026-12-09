#!/usr/bin/python
'''
This script is for the purpose of getting Radar Echo Top data from NOAA site.
It works as below:
1. Read a list of radar site from an ASCII file: site.list
   Then create a directory for each site under data directory
2. use "wget" to get the data, always named sn.last
3. Run a Java util program (from Unidata) to generate a NetCDF3 file,
   which has the radar location info, named sn.nc
4. Use anther python program to process the data, and write the Echo Top
   data to a text file: sn.txt
'''
import os, sys

### @todo: standardize paths and store them in a common config file....
site_filename = "/opt/ngwx/config/radar/site.list"
site_file = open(site_filename, "r")
site_names = site_file.readlines()
#print "site_names = ", site_names

working_dir = "/var/cache/ngwx/radar_data"
python_cmd  = "python /opt/ngwx/bin/gen_ascii.py"
convert_cmd = "java -classpath /opt/ngwx/modules/toolsUI-4.6.jar ucar.nc2.FileWriter -in sn.last -out sn.nc"

radar_RCMs_url = 'ftp://tgftp.nws.noaa.gov/SL.us008001/DF.of/DC.radar/DS.74rcm/'

n = 0
for item in site_names:
    n += 1
   #print "item ", n, ": ", item

    si, dn = item.strip().split('.')
   #print "item ", n, ", si = ", si, ", dn = ", dn

    wdn = working_dir + "/" + dn

    if not os.path.exists(wdn):
        os.makedirs(wdn)

    flnm = "./sn.last"
    os.chdir(wdn)

    if os.path.isfile(flnm):
        os.remove(flnm)

    cmd_line = "wget " + radar_RCMs_url + item.strip() + "/sn.last"
   #print "cmd: ", cmd_line
    os.system(cmd_line)
    os.system(python_cmd)
    os.system(convert_cmd)

#    if (n > 2): sys.exit(0) # for testing purposes!

