import json
import time
import traceback
from random import random
import os
import numpy as np
import torch



BOS = '<bos>'
EOS = '<eos>'
PAD = '<pad>'
INTENT = '<intent>'
ENTITY = '<entity>'


ATTR_TO_SPECIAL_TOKEN = {
    # navigation with spatial anchots
    'navigation': {'bos_token': BOS, 'eos_token': EOS,
                              'additional_special_tokens': [INTENT, ENTITY]},
}


# colors (logging)
red = '\u001b[31;1m'
cyan = '\u001b[36;1m'
green = '\u001b[33;1m'
c_reset = '\u001b[0m'


# entities (NER)
GEO_TAGS = ['GPE', 'GEO', 'LOC', 'FAC', 'ORG']

RUN_MOCK = False
USER_SIMULATOR = False
RUN_GOOGLE_ACTION = True
PRINT_ON = True


def save(filename, conversation, folder='', indent='\t', sort_keys=False):
    path = folder + filename
    with open(path, 'w') as outfile:
        json.dump(conversation, outfile, indent=indent, sort_keys=sort_keys)


def load(filename, folder='', default=None):
    try:
        path = folder + filename
        with open(path) as data:
            return json.load(data)
    except Exception as e:
        print(e)
        return default


def save_txt(filename, lines, folder='', mode='wt'):
    text_file = open(folder+filename, mode)
    if type(lines) == list:
        text_file.writelines(lines)
    else:
        text_file.write(lines)
    text_file.close()


def load_txt(filename, folder=''):
    with open(folder+filename, 'rt') as of:
        text_file = of.readlines()
    return text_file


def ordered(obj):
    if isinstance(obj, dict):
        return sorted((k, ordered(v)) for k, v in obj.items())
    if isinstance(obj, list):
        return sorted(ordered(x) for x in obj)
    else:
        return obj


def cleanup_sentence(sentence):
    sentence = sentence.replace(',', '')
    return sentence if sentence.endswith('. ') else sentence.rstrip() + '.'


def check_empty(lst):
    if not lst:
        return ['NONE']
    return lst


def cleanup_json(json_string):
    return json_string.replace('{}', 'NONE').replace('[]', 'NONE').replace('\"', '').replace(':', '').replace(',', '').\
        replace('{', '').replace('}', '').replace('[', '').replace(']', '')


def update(dictionary, pair):
    """
    We need to use this given that dict.update() does not return the dictionary itself (returns None).
    """
    dictionary.update(pair)
    return dictionary


last_time = None
def print_chrono(label):
    global last_time
    if label == 'start':
        last_time = time.time()
    current = time.time()
    print('Time elapsed for "{}": {}'.format(label, (current - last_time)))
    last_time = current


def from_json(string):
    return json.loads(string)


def to_json(element):
    return json.dumps(element)


def trunc_example(prompt, tokenizer, special_tokens, max_length=None, largest=0):
    try:
        tokenized = tokenizer.encode(prompt, add_special_tokens=True)
        largest = len(tokenized) if len(tokenized) > largest else largest
        extra = len(tokenized) - (max_length if max_length else tokenizer.model_max_length)
        if extra > 0:
            pos = min([tokenized.index(t) for t in special_tokens if t in tokenized])
            rpos = min([tokenized[pos + extra:].index(t) for t in special_tokens if t in tokenized[pos + extra:]])
            tokenized = tokenized[0:pos] + tokenized[pos + extra + rpos:]
        return tokenized, largest
    except:
        traceback.print_exc()
        input('press enter')
        return None, None


def shuffle_dic(d):
    lst = list(d.keys())
    random.shuffle(lst)
    return {k: d[k] for k in lst}


def set_seed(args):
    seed = args['seed'] if isinstance(args, dict) else args.seed
    n_gpu = args['n_gpu'] if isinstance(args, dict) else args.n_gpu
    np.random.seed(seed)
    torch.manual_seed(seed)
    if n_gpu > 0:
        torch.cuda.manual_seed_all(seed)


def subs(line, tok1, tok2):
    """get a substring between special tokens"""
    try:
        return line[line.index(tok1)+len(tok1) if tok1 else 0 : line.index(tok2) if tok2 else len(line)]
    except:
        return ""


# def print_log(label, content):
#     if PRINT_ON:
#         try:
#             if label == 'TURN':
#                 print('\n{}{}: {}\n{}{}'.format(Fore.YELLOW, label, content, ('=' * 40), Style.RESET_ALL))
#             else:
#                 color = Fore.MAGENTA if label == 'SYSTEM\'S UTTERANCE' else Fore.CYAN if label == 'USER\'S UTTERANCE' else Fore.GREEN
#                 print('{}{}:\n\t{}{}'.format(color, label, Style.RESET_ALL, content))
#         except:
#             traceback.print_exc()
#             pass


def initialize_logs(path):
    logs = load(path, default=dict())
    if not logs:
        logs = dict()
    return logs



def save_log(uargs):
    session_id = uargs['ctx']['session_time']
    # threading.Thread(target=save_background, name=None, args=[{'path': get_path_logs(uargs), 'content': uargs['ctx']['logs'][session_id]}]).start()
    save_background({'path': get_path_logs(uargs), 'content': uargs['ctx']['logs'][session_id]})


def get_path_logs(uargs):
    return '{}/{}_{}.json'.format(uargs['ctx']['path_logs'], uargs['ctx']['user_id'], uargs['ctx']['session_time'])


def save_background(args):
    try:
        if args['content']:
            save(args['path'], args['content'])
    except:
        traceback.print_exc()
        return


def record(whatever):
    # pass
    save_txt('record.txt', whatever + '\n\n', mode='a')


def merge_dict(dict1, dict2):
    #print('merging: ', {**dict1, **dict2})
    return {**dict1, **dict2}


idx_img = 1
def upload_file(files):
    '''
    source: https://flask.palletsprojects.com/en/2.3.x/patterns/fileuploads/
    '''

    global idx_img

    if 'file' not in files:
        return ('No file part', None)
    file = files['file']
    print('file: ', file)
    print('files: ', files)
    # Save the picture locally
    # file.save(os.path.join('/home/oromero/tbd-aug-reality-conversational/conv/images', 'image-{}.jpg'.format(idx_img)))
    idx_img += 1
    if file.filename == '':
        return ('No selected file', None)
    # if file and allowed_file(file.filename):
    #     filename = secure_filename(file.filename)
    #     file.save(os.path.join(app.config['UPLOAD_FOLDER'], filename))
    #     return redirect(url_for('download_file', name=filename))
    bytes = file.read()
    return ('success', bytes)