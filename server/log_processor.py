
import globals as g
import sys
import getopt


def process_log(argv):
    arg_filename= ""
    arg_what = "utterances"
    arg_help = "{0} -f <filename> -w <what>".format(argv[0])

    try:
        opts, args = getopt.getopt(argv[1:], "hf:w:", ["help", "filename=", "what="])
    except:
        print(arg_help)
        sys.exit(2)

    for opt, arg in opts:
        if opt in ("-h", "--help"):
            print(arg_help)  # print the help message
            sys.exit(2)
        elif opt in ("-f", "--filename"):
            arg_filename = arg
        elif opt in ("-w", "--what"):
            arg_what = arg

    logs = g.load(filename='data/logs/'+arg_filename, default=dict())

    sessions = []
    if 'session' in logs.keys():
        sessions.append(logs)
    else:
        sessions = list(logs.values())

    for (idx, session) in enumerate(sessions):
        print('Session: {}'.format(session.get('session')))
        results = []
        for t in session['turns']:
            if arg_what == 'utterances':
                if 'utterance' in t:
                    results.append('{}:\t\t{}\n'.format(t['speaker'], t['utterance']))
                    print(results[-1])
        g.save_txt('plain_{}_{}.txt'.format(arg_filename.replace('.json', ''), idx), results, folder='data/logs/')


if __name__ == "__main__":
    process_log(sys.argv)