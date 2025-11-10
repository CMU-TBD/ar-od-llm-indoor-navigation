
import sys
import ollama
import utils as ut
import time


model = 'llava:v1.6'
prompt = 'Describe this image: '
template1 = ut.load_txt('template_vision.txt', 'data/')
template2 = ut.load_txt('template_vision_surroundings.txt', 'data/')


def get_scene_description(images, question='', mode=''):
    global prompt

    print('receiving question for vision:', question)
    if question:
        prompt = template1.format(prompt=question)
    if mode == 'scan-surroundings':
        prompt = template1.format(prompt=template2)
    print('prompt:', prompt)
    resp = ''
    start = time.time()
    for response in ollama.generate(model, prompt, images=images, stream=True, options={
        'num_gpu': 32,
        'main_gpu': 0,
        'num_thread': 48,
        'temperature': 0.0,
        'seed': 42
        # 'top_k': 10,
        # 'top_p': 0.5,
    }):
        resp += response['response']

    # formatting output
    pics = ['photo', 'image']
    ordinals = ['', 'first', 'second', 'third']
    resp = resp.lower()
    for pic in pics:
        for ordinal in ordinals:
            resp = resp.replace('in the {} {}'.format(ordinal, pic), '').replace('the {} {}'.format(ordinal, pic), '')

    print('vision:', resp)
    print('time response:', time.time() - start)
    return resp.replace('\n', '')
