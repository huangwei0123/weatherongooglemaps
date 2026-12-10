#!/usr/bin/python

import Queue
import threading
import os, sys
import optparse

hasMoreTasks = 1

class RemoveImageFiles(object):
    """Class to images of model layer variable"""

    def __init__(self,
                 img_dir=None,
                 verbose=0,
                 dryrun=0):

        """
            img_dir		Directory to save images
            verbose		If display the executing command
            dryrun		Dryrun
        """

        self.img_dir=img_dir
        self.verbose=verbose
        self.dryrun=dryrun

        if(None != img_dir):
            self.blankdir = '%s/blankdir' %(img_dir)
            if(not os.path.isdir(self.blankdir)):
               cmd = 'mkdir -p %s' %(self.blankdir)
               os.system(cmd)

    def get_task_list(self, time_list=None):
        var_list = ['precip', 'convec_precip', 'fog', 'surface_contours',
                    'icing', 'turbulence', 'wind',
                    'UBF', 'CCAT', 'NCSU1', 'DTF',
                    'RichardsonNumber', 'BrownIndex', 'EllrodIndex',
                    'EDR', 'SIGW', 'GTG']

        self.task_list = []

        for var in var_list:
            self.task_list.append([self.img_dir, var, self.verbose, self.dryrun])

        return self.task_list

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

           #Use rsync
           #cmd = 'time rsync -a --delete %s %s' %(self.blankdir, work_dir)
           #cmd = 'time rsync -r --delete %s/blankdir %s/%s_tile' %(x[0], x[0], x[1])
           #cmd = 'time find %s/%s_tile -type d -exec rm -fr' %(x[0], x[1])
           #cmd = 'time find %s/%s_tile -mtime +0.5 -print0 | xargs -0 rm -f' %(x[0], x[1])
           #cmd = 'time find %s/%s_tile -mmin 30 -print0 | xargs -0 rm -f' %(x[0], x[1])
            cmd = 'time find %s/%s_tile -cmin +30 -print0 | xargs -0 rm -f' %(x[0], x[1])

            verbose=int(x[2])
            dryrun=int(x[3])
           #print "\tdryrun = ", dryrun

            if(dryrun):
               #time.sleep(1)
                print "Dryrun Command: ", cmd
            else:
                if(verbose):
                    print "Executing: ", cmd
                os.system(cmd)
        else:
            queueLock.release()

def check_options(options):
    if(options.verbose):
        print "\n"
        for opt, value in options.__dict__.items():
            print 'options', opt, ' = ', value
        print "\n\n"

if __name__ == '__main__':
    maxthreads=4
   #Default settings:
    img_dir='/wxtiles/whuang/images'
   #img_dir='/opt/ngwx/published-tiles'
    dryrun=0

    p = optparse.OptionParser()

    p.add_option('--verbose',        '-v', default="0")
    p.add_option('--img_dir',        '-w', default=img_dir)
    p.add_option('--dryrun',         '-g', default=dryrun)
   #p.add_option('--maxthreads',     '-j', default=maxthreads)
    p.add_option('-j', '--maxthreads', action="store", dest="maxthreads",
                  help="Max Tasks", default=maxthreads)

    options, args = p.parse_args()
    check_options(options)

    rif = RemoveImageFiles(img_dir=options.img_dir,
                           verbose=int(options.verbose),
                           dryrun=int(options.dryrun))

    task_list = rif.get_task_list()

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

