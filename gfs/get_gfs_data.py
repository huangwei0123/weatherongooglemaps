#!/usr/bin/python

from datetime import datetime
import calendar
import os, sys
import optparse
        
class GetGFSdata(object):
    """Class to manage the initial data."""

    def __init__(self,
                 script_dir=None,
                 data_dir=None,
                 gfs_kind="1p00",
                 interval=6,
                 fcst_length=48,
                 wait_minutes=6,
                 debug=0):
        """
           interval is the data interval for the input GFS forecast data.
        """

        self.script_dir = script_dir
        self.data_dir = data_dir
        self.gfs_prod = "http://www.ftp.ncep.noaa.gov/data/nccf/com/gfs/prod"

        self.debug = (debug != 0)

       #gfs_kind = "1p00"        #One degree data
       #gfs_kind = "0p50"        #half degree data
       #gfs_kind = "0p25"        #quartre degree data

        self.gfs_kind     = gfs_kind
        self.interval     = interval
        self.fcst_length  = fcst_length
        self.wait_minutes = wait_minutes

        self.set_start_date()
        self.set_end_date(fcst_length)

        print "self.debug = ", self.debug

        self.commandlists = {}

        if(self.debug):
            print "debug self.start_time = ", self.start_time
            print "debug self.start_timestamp = ", self.start_timestamp

    def set_start_date(self):
        self.dtn = datetime.now()

        self.start_year  = self.dtn.year
        self.start_month = self.dtn.month
        self.start_day   = self.dtn.day
        self.start_hour  = self.interval * (self.dtn.hour / self.interval)
        
        self.start_time = datetime(self.start_year, self.start_month, self.start_day, self.start_hour, 0, 0)
        self.start_timestamp = calendar.timegm(self.start_time.timetuple())
       #Decrease time_interval hours
       #start_timestamp = self.start_timestamp - 3600 * time_interval
        self.start_time = datetime.utcfromtimestamp(self.start_timestamp)

        self.start_year  = self.start_time.year
        self.start_month = self.start_time.month
        self.start_day   = self.start_time.day
        self.start_hour  = self.start_time.hour

        self.start_date = "%4.4d-%2.2d-%2.2d_%2.2d:00:00" %(self.start_year, self.start_month, self.start_day, self.start_hour)

        if(self.debug):
            print "debug self.start_date = ", self.start_date

    def set_end_date(self, interval=6):
        self.end_timestamp = self.start_timestamp + 3600 * interval
        end_time = datetime.utcfromtimestamp(self.end_timestamp)

        self.end_year   = end_time.year
        self.end_month  = end_time.month
        self.end_day    = end_time.day
        self.end_hour   = end_time.hour
       #self.end_minute = end_time.minute
       #self.end_second = end_timp.second

        self.end_date   = "%4.4d-%2.2d-%2.2d_%2.2d:00:00" %(self.end_year, self.end_month, self.end_day, self.end_hour)

        if(self.debug):
            print "debug   self.end_date = ", self.end_date

    def gen_script(self, script_name="get_gfs_data.sh"):
        self.script_name = self.data_dir + '/' + script_name

        self.logfile = "%s/log.%4.4d%2.2d%2.2d.%2.2d" %(self.data_dir, self.start_year, self.start_month, self.start_day, self.start_hour)

        self.gfs_name = "gfs.%4.4d%2.2d%2.2d%2.2d" %(self.start_year, self.start_month, self.start_day, self.start_hour)
        self.gfs_time_str = "%4.4d%2.2d%2.2d%2.2d" %(self.start_year, self.start_month, self.start_day, self.start_hour)

        if(self.debug):
            print "self.script_name = ", self.script_name

        f = open(self.script_name, "w")
        f.write("#!/bin/sh\n\n")
        f.write(" set -x\n\n")
        f.write(" . /home/whuang/.bashrc\n")

        command = " mkdir -p " + self.data_dir
        f.write(command + "\n")

        command = ' cd %s\n\n' %(self.data_dir)
        f.write(command)

        f.write(' last_pid=0\n\n')

        f.write(' function process_data\n')
        f.write(' {\n')
        f.write('    server_name=$1\n')
        f.write('    prod_name=$2\n')
        f.write('    aval_hour=$3\n')
        f.write('    fcst_hour=$4\n')
        f.write('    time_str=$5\n')
        f.write('    wait_minutes=$6\n')
        f.write(' \n')
        f.write('    local_flnm=gfs.t${aval_hour}z.pgrb2.${prod_name}.f${fcst_hour}\n')
        f.write('    remote_flnm=${server_name}/gfs.${time_str}/$local_flnm\n')
        f.write(' \n')
        f.write('    rm -f $local_flnm\n')
        f.write(' \n')
        f.write('    wget $remote_flnm\n')
        f.write(' \n')
        f.write('    nloop=0\n')
        f.write('    while [ ! -f $local_flnm ] && [ $nloop -lt $wait_minutes ]\n')
        f.write('    do\n')
        f.write('       sleep 60\n')
        f.write('       nloop=$[$nloop+1]\n')
        f.write('       wget $remote_flnm\n')
        f.write('    done\n\n')
        command = 'prev_hour=$((${fcst_hour#0} - %d))\n' %(self.interval)
        f.write('    ' + command)
        f.write('    if [ $prev_hour -ge 0 ]\n')
        f.write('    then\n')
        f.write('       if [ $last_pid -gt 0 ]\n')
        f.write('       then\n')
        f.write('          wait $last_pid\n')
        f.write('          echo last task id: $last_pid finished\n')
        f.write('       fi\n')
        command = '%s/gen_nc.sh $aval_hour $prev_hour &\n' %(self.script_dir)
        f.write('       ' + command)
        command = '#python %s/run_pregen_in_pool.py -f $((${fcst_hour#0})) > log.${fcst_hour} &\n' %(self.script_dir)
        f.write('       ' + command)
        f.write('       last_pid=$!\n')
        f.write('       echo task: $last_pid started in background.\n')
        f.write('    fi\n')
        f.write(' }\n')
        f.write(' \n')
        f.write('#Get GFS data\n')
        f.write(' server_name=http://www.ftp.ncep.noaa.gov/data/nccf/com/gfs/prod\n')
        f.write(' wait_minutes=360\n')
        command = ' prod_name=%s\n' %(self.gfs_kind)
        f.write(command)
        command = ' aval_hour=%2.2d\n' %(self.start_hour)
        f.write(command)
        command = ' time_str=%s\n' %(self.gfs_time_str)
        f.write(command)
       #f.write('#for fcst_hour in 000 006 012 018 024 030 036 042 048 054 060 066 072 078 084 090 096 102 108 114 120\n')
       #f.write(' for fcst_hour in 000 006 012 018 024 030 036 042 048 054 060 066 072 078\n')
        fcst_list = ' for fcst_hour in 000'
        fcst_hour = 0
        while (fcst_hour < (self.fcst_length+self.interval)):
            fcst_hour += self.interval
            fcst_list = fcst_list + ' %3.3d' %(fcst_hour)
        f.write(fcst_list + '\n')
        f.write(' do\n')
        f.write('    process_data ${server_name} ${prod_name} ${aval_hour} ${fcst_hour} ${time_str} $wait_minutes\n')
        f.write(' done\n\n')

        f.write(' wait\n')
        f.write(' echo All tasks finished\n\n')

        command = "chmod +x " + self.script_name
        os.system(command)

if __name__ == '__main__':
   #n = 0
   #for a in sys.argv:
   #    print "Arg %d: %s" %(n, a)
   #    n += 1

   #Default settings:
    script_dir   = "/Users/weihuang/gm/gfs"
    data_dir     = "/Users/weihuang/scratch/data"
   #gfs_kind     = "0p25"
    gfs_kind     = "0p50"
    interval     = 6
   #fcst_length  = 120
    fcst_length  = 72
    wait_minutes = 360

    p = optparse.OptionParser()

    p.add_option('--verbose', '-v', default="0")
    p.add_option('--script_dir', '-s', default=script_dir)
    p.add_option('--data_dir', '-d', default=data_dir)
    p.add_option('--gfs_kind', '-k', default=gfs_kind)
    p.add_option('--interval', '-i', default=interval)
    p.add_option('--fcst_length', '-l', default=fcst_length)
    p.add_option('--wait_minutes', '-w', default=wait_minutes)

    options, arguments = p.parse_args()

    if(options.verbose or options.debug):
        print "\n"
        print "verbose = ", options.verbose
        print "script_dir = ", options.script_dir
        print "data_dir = ", options.data_dir
        print "gfs_kind = ", options.gfs_kind
        print "interval = ", options.interval
        print "fcst_length = ", options.fcst_length
        print "\n\n"
    
    getGFSdata = GetGFSdata(script_dir=options.script_dir,
                            data_dir=options.data_dir,
                            gfs_kind=options.gfs_kind,
                            interval=int(options.interval),
                            fcst_length=int(options.fcst_length),
                            wait_minutes=int(options.wait_minutes),
                            debug=int(options.verbose))

    script_name="get_gfs_data.sh"
    getGFSdata.gen_script(script_name=script_name)

   #os.system(options.script_dir + "/" + script_name)

