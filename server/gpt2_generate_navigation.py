from __future__ import absolute_import, division, print_function, unicode_literals

import traceback
import globals as g
import gpt2_generate_common as com
import socket


HOST = "127.0.0.1"  # Standard loopback interface address (localhost)
PORT = 65432        # Port to listen on (non-privileged ports are > 1023)


def init(args):
    args = com.extract_args_basic(args)
    g.set_seed(args)
    models, tokenizers = com.get_model_tokenizer(args)
    return args, models, tokenizers


def pre_execute(args, tokenizer):
    return com.pre_execute(args, tokenizer)


def execute_step(sargs, uargs):
    """
    Processes only one step at a time (for demo purposes).
    Args:
        sargs: system's args
        uargs: user's args
    Returns: user args
    """

    try:
        uargs['prompt'] = '{} {} {}'.format(g.BOS, uargs['utterance'], g.INTENT)
        if sargs['args']['use_onnx']:
            uargs['prediction'] = com.predict_onnx(sargs['args'], sargs['model'], sargs['tokenizer'],
                                                   uargs['prompt'], stop=g.EOS, num_tokens_to_produce=600)
        else:
            uargs['prediction'] = com.predict(sargs['args'], sargs['model'], sargs['tokenizer'],
                                              sargs['special_tokens'], uargs['prompt'], stop=g.EOS, length=300)
        pos = uargs['prediction'].find(g.ENTITY)
        uargs['intent'] = uargs['prediction'][:pos].strip()
        uargs['entity'] = uargs['prediction'][pos+len(g.ENTITY):].strip()
        print('gpt2:', uargs)

    except Exception:
        handle_exception()
    return uargs


def handle_exception():
    traceback.print_exc()
    # g.print_log('ERROR', traceback.format_exc())



args = {'model_type': 'gpt2',
        'model_name_or_path': 'models/output_navigation/',
        'scenario': 'navigation',
        'use_onnx': False,
        'temperature': 0.0,
        'num_samples': 1}
args, model, tokenizer = init(args)
special_tokens = pre_execute(args, tokenizer)
sargs = {'args': args,
        'model': model,
        'tokenizer': tokenizer,
        'special_tokens': special_tokens}

print('\n\n' + ('=' * 100))


def test():
    while True:
        utterance = input('say something: ')
        if utterance != 'bye':
            uargs = {'utterance': utterance}
            uargs = execute_step(sargs, uargs)
        else:
            exit()


def run_server():
    print('Running GPT-2 server...')
    while True:
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            s.bind((HOST, PORT))
            s.listen()
            conn, addr = s.accept()
            with conn:
                print("Connected by {}".format(addr))
                while True:
                    data = conn.recv(1024)
                    if data:
                        utterance = str(data, encoding='utf-8')
                        print('Received:', utterance)
                        uargs = {'utterance': utterance}
                        uargs = execute_step(sargs, uargs)
                        response = '{}@@{}'.format(uargs.get('intent', ''), uargs.get('entity', ''))
                        conn.sendall(bytes(response, 'utf-8'))
                    else:
                        break


if __name__ == "__main__":
    run_server()
    # test()



