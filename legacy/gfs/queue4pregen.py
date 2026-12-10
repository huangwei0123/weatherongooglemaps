#!/usr/bin/python

from datetime import datetime
import calendar
import Queue
import threading
import time
import os, sys
import optparse

hasMoreTasks = 1

class Pregen4GFSquarterDegreeData(object):
    """Class to pre-generate images for GFS 0.25 degree data."""

    def __init__(self,
                 web_dir=None,
                 data_dir=None,
                 interval=6, 
                 startZoomLevel=2, 
                 endZoomLevel=2, 
                 date_str=None,
                 verbose=0,
                 dryrun=0):

        """
            web_dir		Directory to save images
            data_dir		Directory where GFS 0.25 degree data is stored
            interval		The GFS data interval.
            startZoomLevel	Start zoom level
            endZoomLevel	End zoom level
            date_str		Date string of the GFS (NetCDF) file (name).
            verbose		If display the executing command
            dryrun		Dryrun
        """

        self.web_dir=web_dir
        self.data_dir=data_dir
        self.interval=interval
        self.startZoomLevel=startZoomLevel
        self.endZoomLevel=endZoomLevel
        self.date_str=date_str
        self.verbose=verbose
        self.dryrun=dryrun

        self.pre_list = [1000, 850, 700, 600, 500, 400, 300, 250, 200, 150, 100]
        self.hgt_list = [   0,  40, 100, 140, 180, 240, 300, 340, 390, 450, 530]

    def get_task_list(self, time_list=None):
        if time_list == None:
            time_list = range(6, 78, 6)

        vars_list = ['precip', 'convec_precip', 'fog', 'surface_contours']
        vari_list = ['icing']
        varm_list = ['wind', 'turbulence',
#                    'DTF', 'Frontogenesis', 'BrownIndex', 'CCAT',
                     'GTG', 'EDR', 'SIGW', 'NCSU1', 'UBF', 'EllrodIndex']
       #pres_list = ["1000", "850", "700", "600", "500", "400", "300", "250", "200", "150", "100"]
       #icep_list = ["1000", "850", "700", "600", "500", "400"]
        pres_list = ["850", "700", "600", "500", "400", "300", "250", "200", "150", "100"]
        icep_list = ["850", "700", "600", "500", "400"]
        sglp_list = ["1000"]

       #print "vars_list=", vars_list
       #print "time_list=", time_list
       #print "pres_list=", pres_list

        self.task_list = []

        for hour in time_list:
            for var in vars_list:
                for pres in sglp_list:
                    self.task_list.append([var, hour, pres,
                              self.startZoomLevel,
                              self.endZoomLevel,
                              self.date_str,
                              self.web_dir,
                              self.data_dir,
                              self.verbose,
                              self.dryrun])
            for var in vari_list:
                for pres in icep_list:
                    self.task_list.append([var, hour, pres,
                              self.startZoomLevel,
                              self.endZoomLevel,
                              self.date_str,
                              self.web_dir,
                              self.data_dir,
                              self.verbose,
                              self.dryrun])
            for var in varm_list:
                for pres in pres_list:
                    self.task_list.append([var, hour, pres,
                              self.startZoomLevel,
                              self.endZoomLevel,
                              self.date_str,
                              self.web_dir,
                              self.data_dir,
                              self.verbose,
                              self.dryrun])
        return self.task_list

    def date_str2timestamp(self):
       #print "date_str = ", self.date_str
        ymdh  = int(self.date_str)
        ymd   = ymdh / 100
        ym    = ymd  / 100
        year  = ym   / 100
        month = ym   % 100
        day   = ymd  % 100
        hour  = ymdh % 100

       #print 'year: %4.4d, month: %2.2d, day: %2.2d, hour: %2.2d' %(year, month, day, hour)

        dt = datetime(year, month, day, hour, 0, 0)
       #print "dt = ", dt
        timestamp = calendar.timegm(dt.timetuple())
       #print "timestamp = ", timestamp

        return timestamp

    def get_fl_from_pressure(self, pres):
        rv = 1000
        ipre = int(pres)

        nps = len(self.pre_list)
       #print "nps = ", nps

        for n in range(0, nps):
           #print "ipre = ", ipre, ", self.pre_list[", n, "] = ", self.pre_list[n]
            if(self.pre_list[n] == ipre):
                rv = self.hgt_list[n]
                break

        return rv

    def check_image(self, task_list):
        timestamp = self.date_str2timestamp()

        new_task_list = []

       #print "len(task_list) = ", len(task_list)
        n = 0

        for x in task_list:
            n = n + 1
           #print "No. ", n, ", x: ", x
           #print "x[2]: ", x[2]

            fl = self.get_fl_from_pressure(x[2])

           #print "fl: ", fl

            time_dir = '%s/%s_tile/z_2/t_%d' %(x[6], x[0], timestamp)

           #print "time_dir: ", time_dir

            if(x[0] in ["surface_contours", "precip", "convec_precip", "fog"]):
               image_dir = time_dir + '/fh_%d' %(x[1])
              #print "image_dir: ", image_dir
            else:
               image_dir = time_dir + '/fh_%d/FL%d' %(x[1], fl)
              #print "image_dir: ", image_dir

            image_name = image_dir + '/%s_tile_x_0_y_0_z_2.png' %(x[0])
    
           #print "image_name %d: %s" %(n, image_name)

            if(not os.path.isfile(image_name)):
                new_task_list.append(x)
                print "Not existed image_name (%d, %s):" %(n, image_name)
           #else:
           #    print "Existed image_name (%d, %s): " %(n, image_name)

       #print "len(task_list) = ", len(task_list)

        return new_task_list


class nclThread (threading.Thread):
    def __init__(self, threadID, name, q):
        threading.Thread.__init__(self)
        self.threadID = threadID
        self.name = name
        self.q = q

    def run(self):
       #print "Starting " + self.name
        process_data(self.name, self.q)
       #print "Exiting " + self.name

def process_data(threadName, q):
   #print "process_data start running...."
    while hasMoreTasks:
        queueLock.acquire()
        if not workQueue.empty():
            data = q.get()
            queueLock.release()
           #print "%s processing %s" % (threadName, data)

            x = data

            GTG_HOME='/wxtiles/whuang/plot_gfs2'

           #cmd = '. ~/.bashrc; export GTG_HOME=%s; time ncl ' % (GTG_HOME)
            cmd = '. ~/.bashrc; export GTG_HOME=%s; /opt/local/ncarg/bin/ncl -Q ' % (GTG_HOME)
            cmd = cmd + '"productName=\\"%s\\"" ' % (x[0])
            cmd = cmd + '"fcHour=%d" ' % (x[1])
            cmd = cmd + '"flPressure=\\"%s\\"" ' % (x[2])
            cmd = cmd + '"startZoomLevel=%s" ' % (x[3])
            cmd = cmd + '"endZoomLevel=%s" ' % (x[4])
            cmd = cmd + '"date_str=\\"%s\\"" ' % (x[5])
            cmd = cmd + '"web_dir=\\"%s\\"" ' % (x[6])
            cmd = cmd + '"data_dir=\\"%s\\"" ' % (x[7])
            cmd = cmd + '"debug=False" '
            cmd = cmd + '${GTG_HOME}/pregen4domain.ncl > /tmp/gtg/log.%d%s%s' % (x[1], x[0], x[2])

            verbose=int(x[8])
            dryrun=int(x[9])
           #print "\tdryrun = ", dryrun

            if(dryrun):
               #time.sleep(1)
                print "Dryrun Command: ", cmd
            else:
                if(verbose):
                    print "Executing: ", cmd
                os.system(cmd)

               #print "Testing: ", cmd
               #time.sleep(1)
        else:
            queueLock.release()

def get_date_str(interval=6):
    dtn = datetime.now()

    year  = dtn.year
    month = dtn.month
    day   = dtn.day
    hour  = interval * (dtn.hour / interval)

    fcsttime = datetime(year, month, day, hour, 0, 0)
    timestamp = calendar.timegm(fcsttime.timetuple())
   #Decrease time_interval hours
   #timestamp = timestamp - 3600 * time_interval
    fcsttime = datetime.utcfromtimestamp(timestamp)

    year  = fcsttime.year
    month = fcsttime.month
    day   = fcsttime.day
    hour  = fcsttime.hour

    date_str = "%4.4d%2.2d%2.2d%2.2d" %(year, month, day, hour)

    return date_str

def is_data_available(options, max_wait_time=3600, wait_interval=60):
    data_filename = '%s/gfs.%s.nc' %(options.data_dir, options.date_str)

    wait_time = 0
    data_available = 0

    cmd = 'sleep %d' %(wait_interval)

    if(wait_interval < 1):
        wait_interval = 1

    if(max_wait_time < 60):
        max_wait_time = 60

    while(wait_time < max_wait_time):
        if(os.path.isfile(data_filename)):
            print "data file <%s> exists." %(data_filename)
            wait_time += max_wait_time
            data_available = 1
        else:
            print "data file <%s> does not exist." %(data_filename)
            wait_time += wait_interval
            print "Command: ", cmd
           #os.system(cmd)

    return data_available

def check_options(options):
    if(options.verbose or options.dryrun):
        print "\n"
        print "dryrun = ", options.dryrun
        print "verbose = ", options.verbose
        print "web_dir = ", options.web_dir
        print "data_dir = ", options.data_dir
        print "interval = ", options.interval
        print "date_str = ", options.date_str
        print "startZoomLevel = ", options.startZoomLevel
        print "endZoomLevel = ", options.endZoomLevel
        print "maxthreads = ", options.maxthreads
        print "\n\n"

if __name__ == '__main__':
    maxthreads=8
   #Default settings:
    web_dir='/wxtiles/whuang/images'
   #web_dir='/opt/ngwx/published-tiles'
    data_dir='/wxtiles/whuang/gfs_data'
    interval=6
    startZoomLevel=2
    endZoomLevel=5
    fcst_hour=None
    dryrun=0
    date_str=get_date_str(interval=interval)

    p = optparse.OptionParser()

    p.add_option('--verbose',        '-v', default="0")
    p.add_option('--web_dir',        '-w', default=web_dir)
    p.add_option('--data_dir',       '-d', default=data_dir)
    p.add_option('--interval',       '-i', default=interval)
    p.add_option('--date_str',       '-t', default=date_str)
    p.add_option('--startZoomLevel', '-s', default=startZoomLevel)
    p.add_option('--endZoomLevel',   '-e', default=endZoomLevel)
    p.add_option('--fcst_hour',      '-f', default=fcst_hour)
    p.add_option('--dryrun',         '-g', default=dryrun)
   #p.add_option('--maxthreads',     '-j', default=maxthreads)
    p.add_option('-j', '--maxthreads', action="store", dest="maxthreads",
                  help="Max Tasks", default=maxthreads)

    options, args = p.parse_args()
    check_options(options)

    pgd = Pregen4GFSquarterDegreeData(
          web_dir=options.web_dir,
          data_dir=options.data_dir,
          interval=int(options.interval),
          startZoomLevel=int(options.startZoomLevel),
          endZoomLevel=int(options.endZoomLevel),
          date_str=options.date_str,
          verbose=int(options.verbose),
          dryrun=int(options.dryrun))

    if options.fcst_hour != None:
        time_list = [ int(options.fcst_hour) ]
       #print "time_list:", time_list
        task_list = pgd.get_task_list(time_list = time_list)
    else:
        task_list = pgd.get_task_list()

    data_ready = is_data_available(options)

    total_tasks = len(task_list)

    queueLock = threading.Lock()
    workQueue = Queue.Queue(total_tasks)
    threads = []

    print "Generating threads."

   #Create new threads
    for n in range(0, options.maxthreads):
        threadID = n + 1
        tName = "Thread_%d" % (n)
        thread = nclThread(threadID, tName, workQueue)
        thread.start()
        threads.append(thread)

    print "Finished generating threads."

    n = 0
   #Fill the queue
    queueLock.acquire()

    for task in task_list:
       #print "task ", n, task
        workQueue.put(task)
        n += 1

    queueLock.release()

    print "Finished adding queue."

   #Wait for queue to empty
    while not workQueue.empty():
        pass

   #Notify threads it's time to exit
    hasMoreTasks = 0

   #Wait for all threads to complete
    for t in threads:
        t.join()

    print "All Done!"

