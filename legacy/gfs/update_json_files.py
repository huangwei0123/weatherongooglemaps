#!/usr/bin/python

from multiprocessing import Pool, TimeoutError
from datetime import datetime
import calendar
import optparse
import time
import os, sys

class UpdateJsonFile(object):
    """Class to update json files"""
    def __init__(self,
                 web_dir=None,
                 productName='wind',
                 timestamp=None,
                 fcst_interval=6,
                 fcst_length=72,
                 zoom_depth=20,
                 debug=0):
        """
            web_dir             Directory where json file sit
            productName         Product Name, such as "wind"
            timestamp           Current epoch time.
            fcst_interval       forecast interval
            fcst_length         forecast length
            zoom_depth          Start zoom level
            debug               Debug flag
        """

        self.web_dir=web_dir
        self.productName=productName
        self.timestamp=timestamp
        self.fcst_interval=fcst_interval
        self.fcst_length=fcst_length
        self.zoom_depth=zoom_depth
        self.debug=debug

        if fcst_interval == None:
           self.fcst_interval=6

        if self.fcst_interval < 1:
           self.fcst_interval = 1

        if timestamp == None:
           self.timestamp = self.get_timestamp()

        self.build_forecastHour()
        self.build_issue_time()
        self.build_eKeys()
        self.build_validtimes()
        self.build_zoomLevel()

    def set_web_dir(self, web_dir=None):
        self.web_dir = web_dir

    def get_timestamp(self):
        self.dtn = datetime.now()

        self.start_year  = self.dtn.year
        self.start_month = self.dtn.month
        self.start_day   = self.dtn.day
        self.start_hour  = self.fcst_interval * (self.dtn.hour / self.fcst_interval)

        self.start_time = datetime(self.start_year, self.start_month, self.start_day, self.start_hour, 0, 0)
        self.start_timestamp = calendar.timegm(self.start_time.timetuple())

       #self.start_time = datetime.utcfromtimestamp(self.start_timestamp)

       #self.start_year  = self.start_time.year
       #self.start_month = self.start_time.month
       #self.start_day   = self.start_time.day
       #self.start_hour  = self.start_time.hour

       #self.start_date = "%4.4d-%2.2d-%2.2d_%2.2d:00:00" %(self.start_year, self.start_month, self.start_day, self.start_hour)

       #if(self.debug):
       #    print "debug self.start_date = ", self.start_date

        print "debug self.start_start_timestamp = ", self.start_timestamp

        return self.start_timestamp

    def build_forecastHour(self):
        #------------------------------------------------------------------
        #    Template of eKeys-forecastHour.json
        #------------------------------------------------------------------
        """
        {
	            "product": "wind_tile",
	            "keyName": "forecastHour",
	            "key_values": [
		            "6", "12", "18", "24", "30", "36", "42", "48", "54", "60", "66", "72"
	            ]
        }
        """

        if self.web_dir == None:
            flnm = 'eKeys-forecastHour.json'
        else:
            flnm = self.web_dir + '/%s_tile/eKeys-forecastHour.json' %(self.productName)

        f = open(flnm, "w")
        f.write('{\n')
        line = '\t"product": "%s_tile",\n' %(self.productName)
        f.write(line)
        f.write('\t"keyName": "forecastHour",\n')
        f.write('\t"key_values": [\n')
        line = '\t\t'
        self.fcst_list = range(self.fcst_interval, self.fcst_length, self.fcst_interval)
        for hour in self.fcst_list:
            line = line + '"%d", ' %(hour)
        line = line + '"%d"\n' %(self.fcst_length)
        self.fcst_list.append(self.fcst_length)
        f.write(line)
        f.write('\t]\n')
        f.write('}\n')
        f.close()

    def build_issue_time(self):
       #------------------------------------------------------------------
       #    Template of eKeys-issue_time.json
       #------------------------------------------------------------------
        """
        {
		    "product": "fog_tile",
		    "keyName": "issue_time",
		    "key_values": [
		    	    "1466056800"
		    ]
        }
        """

        if self.web_dir == None:
            flnm = 'eKeys-issue_time.json'
        else:
            flnm = self.web_dir + '/%s_tile/eKeys-issue_time.json' %(self.productName)

        f = open(flnm, "w")
        f.write('{\n')
        line = '\t"product": "%s_tile",\n' %(self.productName)
        f.write(line)
        f.write('\t"keyName": "issue_time",\n')
        f.write('\t"key_values": [\n')
        line = '\t\t"%d"\n' %(self.timestamp)
        f.write(line)
        f.write('\t]\n')
        f.write('}\n')
        f.close()

    def build_eKeys(self):
       #------------------------------------------------------------------
       #    Template of eKeys.json
       #------------------------------------------------------------------
        """
        {
            	"product": "fog_tile",
            	"keys": [
            		{ "keyName": "issue_time", "key_values": [ "1466056800" ] },
            		{ "keyName": "validTime", "key_values": [ "1466078400","1466100000","1466121600","1466143200","1466164800","1466186400","1466208000","1466229600","1466251200","1466272800","1466294400","1466316000" ] },
            		{ "keyName": "forecastHour", "key_values": [ "6", "12", "18", "24", "30", "36", "42", "48", "54", "60", "66", "72" ] },
            		{ "keyName": "nullKey", "key_values": [] },
            		{ "keyName": "zoomLevel", "key_values": [ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 ] }
            	]
        }
        """

        if self.web_dir == None:
            flnm = 'eKeys.json'
        else:
            flnm = self.web_dir + '/%s_tile/eKeys.json' %(self.productName)

        f = open(flnm, "w")
        f.write('{\n')
        line = '\t"product": "%s_tile",\n' %(self.productName)
        f.write(line)
        f.write('\t"keys": [\n')
        line = '\t\t{ "keyName": "issue_time", "key_values": [ "%d" ] },\n' %(self.timestamp)
        f.write(line)
        vline = '\t\t{ "keyName": "validTime", "key_values": [ '
        fline = '\t\t{ "keyName": "forecastHour", "key_values": [ '
        time_list = range(self.fcst_interval, self.fcst_length, self.fcst_interval)
        for hour in time_list:
            timestamp = self.timestamp + 3600 * hour
            vline = vline + '"%d", ' %(timestamp)
            fline = fline + '"%d", ' %(hour)
        timestamp = self.timestamp + 3600 * self.fcst_length
        vline = vline + '"%d" ] },\n' %(timestamp)
        fline = fline + '"%d" ] },\n' %(self.fcst_length)
        f.write(vline)
        f.write(fline)
        f.write('\t\t{ "keyName": "nullKey", "key_values": [] },\n')
        zline = '\t\t{ "keyName": "zoomLevel", "key_values": [ '
        for zl in range(0, self.zoom_depth):
            zline = zline + '%d, ' %(zl)
        zline = zline + '%d ] }\n' %(self.zoom_depth)
        f.write(zline)
        f.write('\t]\n')
        f.write('}\n')
        f.close()

    def build_validtimes(self):
       #------------------------------------------------------------------
       #    Template of eKeys-validtimes.json
       #------------------------------------------------------------------
        """
        {
            	"key_values": [
            		"1466078400","1466100000","1466121600","1466143200","1466164800","1466186400","1466208000","1466229600","1466251200","1466272800","1466294400","1466316000"
            	]
        }
        """

        if self.web_dir == None:
            flnm = 'eKeys-validtimes.json'
        else:
            flnm = self.web_dir + '/%s_tile/eKeys-validtimes.json' %(self.productName)

        self.timestamp_list = []

        f = open(flnm, "w")
        f.write('{\n')
       #line = '\t"product": "%s_tile",\n' %(self.productName)
       #f.write(line)
        f.write('\t"key_values": [\n')
        line = '\t\t'
        time_list = range(self.fcst_interval, self.fcst_length, self.fcst_interval)
        for hour in time_list:
            timestamp = self.timestamp + 3600 * hour
            self.timestamp_list.append(timestamp)
            line = line + '"%d", ' %(timestamp)
        timestamp = self.timestamp + 3600 * self.fcst_length
        self.timestamp_list.append(timestamp)
        line = line + '"%d" ] },' %(timestamp)
        f.write(line)
        f.write('\t]\n')
        f.write('}\n')
        f.close()

    def build_zoomLevel(self):
       #------------------------------------------------------------------
       #    Template of eKeys-zoomLevel.json
       #------------------------------------------------------------------
        """
	{
		"product": "wind_tile",
		"keyName": "zoomLevel",
		"key_values": [
			0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20
		]
	}
	"""

        if self.web_dir == None:
            flnm = 'eKeys-zoomLevel.json'
        else:
            flnm = self.web_dir + '/%s_tile/eKeys-zoomLevel.json' %(self.productName)

        f = open(flnm, "w")
        f.write('{\n')
        line = '\t"product": "%s_tile",\n' %(self.productName)
        f.write(line)
        f.write('\t"keyName": "zoomLevel",\n')
        f.write('\t"key_values": [ \n')
        zline = '\t\t'
        for zl in range(0, self.zoom_depth):
            zline = zline + '%d, ' %(zl)
        zline = zline + '%d\n' %(self.zoom_depth)
        f.write(zline)
        f.write('\t]\n')
        f.write('}\n')
        f.close()

    def update_timestamp(self):
        work_dir = self.web_dir + '/%s_tile/z_2/t_%d' %(self.productName, self.timestamp)

       #print "os.path.isdir(", work_dir, ") : ", os.path.isdir(work_dir)
       #print "os.path.exists(", work_dir, "): ", os.path.exists(work_dir)

        if(not os.path.isdir(work_dir)):
           self.timestamp -= 3600 * self.fcst_interval

           if((self.timestamp_list[0] - self.timestamp) > (3600 * self.fcst_interval)):
              nfs = len(self.fcst_list)
              for n in range(0, nfs):
                  self.timestamp_list[n] -= (3600 * self.fcst_interval)

           self.nut += 1
           if(self.nut < 3):
               self.update_timestamp()
           self.nut = 0

    def link_validtime(self):
       #print 'self.fcst_list:', self.fcst_list
       #print 'self.timestamp_list:', self.timestamp_list
        self.nut = 0

        product_home = self.web_dir + '/%s_tile' %(self.productName)

        self.update_timestamp()

        nfs = len(self.fcst_list)

        for zl in range(2, 6):
            zoom_dir = product_home + '/z_%d' %(zl)
            for n in range(0, nfs):
                work_dir = product_home + '/z_%d/t_%d/fh_%d' %(zl, self.timestamp, self.fcst_list[n])
               #print "os.path.isdir(", work_dir, ") : ", os.path.isdir(work_dir)
                if(os.path.isdir(work_dir)):
                    vt_dir = 'vt_%d' %(self.timestamp_list[n])
                    cmd = '#!/bin/sh; cd %s; ln -sf %s %s' %(zoom_dir, work_dir, vt_dir)
                    print "Executing: ", cmd
                   #os.system(cmd)

    def remove_old_dir(self):
        old_timestamp = self.timestamp - 3600 * self.fcst_interval
        product_home = self.web_dir + '/%s_tile' %(self.productName)

        for zl in range(2, 6):
            zoom_dir = product_home + '/z_%d' %(zl)
            old_dir = product_home + '/z_%d/t_%d' %(zl, old_timestamp)
            vt_dir = 'vt_%d' %(old_timestamp)
            t_dir = 't_%d' %(old_timestamp)
            if(os.path.isdir(old_dir)):
                cmd = '#!/bin/sh; cd %s; rm -rf %s %s' %(zoom_dir, t_dir, vt_dir)
                print "Executing: ", cmd
               #os.system(cmd)

if __name__ == '__main__':
   #n = 0
   #for a in sys.argv:
   #    print "Arg %d: %s" %(n, a)
   #    n += 1

   #Default settings:
   #web_dir='/opt/ngwx/published-tiles'
    web_dir=None
    productName='wind'
    timestamp=None
    fcst_interval=6
    fcst_length=72
    zoom_depth=20

    p = optparse.OptionParser()

    p.add_option('--verbose',       '-v', default="0")
    p.add_option('--web_dir',       '-w', default=web_dir)
    p.add_option('--productName',   '-p', default=productName)
    p.add_option('--timestamp',     '-t', default=timestamp)
    p.add_option('--fcst_interval', '-i', default=fcst_interval)
    p.add_option('--fcst_length',   '-l', default=fcst_length)
    p.add_option('--zoom_depth',    '-z', default=zoom_depth)
    p.add_option('--debug',         '-g', default="0")

    options, arguments = p.parse_args()

    if(int(options.verbose) or int(options.debug)):
        print "\n"
        print "verbose       = ", options.verbose
        print "web_dir       = ", options.web_dir
        print "productName   = ", options.productName
        print "timestamp     = ", options.timestamp
        print "fcst_interval = ", options.fcst_interval
        print "fcst_length   = ", options.fcst_length
        print "zoom_depth    = ", options.zoom_depth
        print "\n\n"

    ujf = UpdateJsonFile(web_dir=options.web_dir,
                         productName=options.productName,
                         timestamp=options.timestamp,
                         fcst_interval=options.fcst_interval,
                         fcst_length=options.fcst_length,
                         zoom_depth=options.zoom_depth,
                         debug=options.debug)

   #web_dir='/opt/ngwx/published-tiles'
    web_dir='/wxtiles/whuang/images'
    ujf.set_web_dir(web_dir)
    ujf.link_validtime()
    ujf.remove_old_dir()

