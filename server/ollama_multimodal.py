import random
import sys
import time

import httpx
from ollama import generate
from rich.console import Console

# latest = httpx.get('https://xkcd.com/info.0.json')
# latest.raise_for_status()
#
# if len(sys.argv) > 1:
#   num = int(sys.argv[1])
# else:
#   num = random.randint(1, latest.json().get('num'))
#
# comic = httpx.get(f'https://xkcd.com/{num}/info.0.json')
# comic.raise_for_status()
#
# print(f'xkcd #{comic.json().get("num")}: {comic.json().get("alt")}')
# print(f'link: https://xkcd.com/{num}')
# print('---')
#
# raw = httpx.get(comic.json().get('img'))
# raw.raise_for_status()

console = Console()

# image_files = ['images/bus 28x.jpeg', 'images/bus g31.jpg', 'images/bus forbes.jpeg']  #
image_files = ['images/IMG_0535.JPG', 'images/IMG_0536.JPG', 'images/IMG_0537.JPG']
image_bytes = []

for image in image_files:
    with open(image, "rb") as file:
        image_bytes.append(file.read())

model = 'llava'
print('Generating an output for image \"{}\" using model \"{}\"'.format(image_files, model))

# for response in generate('llava', 'explain this comic:', images=[raw.content], stream=True):
# describe in detail this image

print('Type your question below about image "{}". Type "bye" to exit:\n'.format(image_files))
while True:
    question = input('\n[user]: ')
    if question == 'bye':
        break
    resp = ''
    start = time.time()
    for response in generate(model, question, images=image_bytes, stream=True, options={
        'temperature': 0,
        # 'top_p': 0.9,
        'seed': 42,
    }):
        resp += response['response']
    end = time.time() - start
    print('[system]: ', resp)
    print('Response time: ', end)

print()
