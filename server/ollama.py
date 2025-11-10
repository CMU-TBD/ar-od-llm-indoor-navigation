

# activate env: source tbd-aug-reality/conv/venv/bin/activate
# source: https://github.com/jmorganca/ollama/blob/main/docs/tutorials/langchainpy.md

from langchain.llms import Ollama
from langchain.document_loaders import WebBaseLoader
from langchain.text_splitter import RecursiveCharacterTextSplitter
from langchain.embeddings import GPT4AllEmbeddings
from langchain.vectorstores import Chroma
from langchain.chains import RetrievalQA


ollama = Ollama(base_url='http://localhost:11434', model='llama2')


def do_mythology():
    question = "Who is Neleus and who is in Neleus' family?"
    print('1. Without Langchain:')
    print(ollama(question))

    loader = WebBaseLoader("https://www.gutenberg.org/files/1727/1727-h/1727-h.htm")
    data = loader.load()
    print('2.')

    text_splitter = RecursiveCharacterTextSplitter(chunk_size=500, chunk_overlap=0)
    all_splits = text_splitter.split_documents(data)
    print('3.')

    vectorstore = Chroma.from_documents(documents=all_splits, embedding=GPT4AllEmbeddings())
    print('4.')

    docs = vectorstore.similarity_search(question)
    len(docs)
    print('5.')

    # ollama = Ollama(base_url='http://localhost:11434', model='llama2')
    print('6.')
    qachain = RetrievalQA.from_chain_type(ollama, retriever=vectorstore.as_retriever())
    print('7. With Langchain')
    print(qachain({"query": question}))


def do_sky():
    print(ollama('why the sky is blue'))


def do_obj_detection():
    template = 'You are a robust computer vision system designed for scene understanding. Assume that objects are ' \
               'identified through a camera, and you are provided with a list of detected objects, including the ' \
               'coordinates of their upper-left and lower-right corners of the bounding boxes, along with the distance ' \
               'from the camera to each object. Your work is to interpret and understand the spatial relationships ' \
               'between those objects and provide a scene description for a person who is blind. As an output, provide ' \
               'as much information as possible while avoiding repeating information. The output should not include ' \
               'information about the bounding boxes, use that information instead to reason and do spatial inferences ' \
               'about where objects are located, whether they are closer and farther from each other, whether they ' \
               'belong to a composite object (if applicable), whether there are occlusions (if applicable), and any ' \
               'other detailed information you can reason about. For instance, given the json input below,  you will ' \
               'interpret, understand, think and generate a scene description as detailed as possible. That is: <input>: ' \
               '{"objects": [{"object": "person", "upper-left": [10,60], "lower-right": [15,70], "distance": 25}, ' \
               '{"object": "person", "upper-left": [15,65], "lower-right": [20,70], "distance": 25}, {"object": "table",' \
               '"upper-left": [20,78], "lower-right": [25,80], "distance": 3}, {"object": "entity", "upper-left": ' \
               '[18,65], "lower-right": [30,80], "distance": 1}, {"object": "person", "upper-left": [40,65], ' \
               '"lower-right": [43,75], "distance": 50}, {"object": "cabinets", "upper-left": [50,5],"lower-right": ' \
               '[60,20], "distance": 15}, {"object": "door", "upper-left": [22,68], "lower-right": [24,78], "distance": ' \
               '50, "features": {"material": "glass", "handle": "knob", "opens": "turn the knob on the right", ' \
               '"communicates": "dining room"}}], "memory": {"previously-visited-places": ["living room"]}}. Now, you ' \
               'will generate the <output> by thinking step by step: '\
               '1. List and group objects. In this case: "There are three people, a table, a door, cabinets, and an entity. "' \
               '2. Identify spatial relationships. In this case:, "There are three people, two on the left side and one ' \
               'on the right side. There is a table in the center, an entity in front of the table, and a door behind it. ' \
               'There are some cabinets on the right and on top of the person on the right. "' \
               '3. Infer compositionality and disambiguate objects labeled as "entity". In this case, since the closest ' \
               'objects to the entity are a person and the table behind it, the entity could be a chair. i.e., ' \
               '"There are three people, two on the left side and one on the right side. There is a table in the center, ' \
               'a door behind it, and an object in front of the table that could be a chair. There are some cabinets on ' \
               'the right and on top of the person on the right. "' \
               '4. Infer the status of objects and what people are doing. In this case, since one of the two people on ' \
               'the left is smaller than the other but they are both at roughly a similar distance, then the person is ' \
               'either smaller, a kid, or is seated. Since there is a table next to that smaller person then one could ' \
               'infer that the person may be sitting. i.e., "There are three people, two on the left side and one on ' \
               'the right side. There is a table in the center, a door behind it, and an object in front of the table ' \
               'that could be a chair. One of the persons on the left is seated at the table. There are also some ' \
               'cabinets on the right and on top of the person on the right. "' \
               '5. Extract information about objects that have a "features" slot: "There are three people, two on the ' \
               'left side and one on the right side. There is a table in the center, a door behind it, and an object in ' \
               'front of the table that could be a chair. One of the persons on the left is seated at the table. The ' \
               'door is a glass door that communicates with the dining room and can be opened by turning the knob to ' \
               'the right of the door. There are also some cabinets on the right and on top of the person on the right. "' \
               '6. Infer the place based on the memory content and the observed objects. In this case, since there is a ' \
               'table, chairs, and cabinets, and since the previously visited place is the living room and the door ' \
               'communicates with the dining room, this place looks like the kitchen of a house. i.e., "This place ' \
               'seems to be the house kitchen. There are three people, two on the left side and one on the right side. ' \
               'There is a table in the center, a door behind it, and an object in front of the table thatcould be a ' \
               'chair. One of the persons on the left seems to be seated at the table. The door is a glass door that ' \
               'communicates with the dining room and can be opened by turning the knob that is located at the right ' \
               'of the door. There are also some cabinets on the right and on top of the person on the right. "' \
               '7. This is a description of a place offered to a blind person. Regroup and restate the description in ' \
               'such a way that is easy to understand and remember <final-version>: "This place seems to be the house ' \
               'kitchen. Three people are here: two on the left and one on the right. In the middle, there is a table ' \
               'with someone seated at it, and in front of it, there is an object, perhaps a chair. Behind the table, ' \
               'there is a glass door leading to the dining room. You can open it by turning the knob located at the ' \
               'right of the door. On the right side of the scene, there are cabinets, and they are situated above the ' \
               'person on the right. ".'

    prompt = 'Now, follow the same step-by-step reasoning for the json <input> below:' \
               '{"objects":[{"object":"clock","lower-right":[177,627],"upper-left":[25,490]},{"object":"entity",' \
               '"lower-right":[176,381],"upper-left":[false,106]},{"object":"furniture","lower-right":[323,787],' \
               '"upper-left":[false,441]},{"object":"houseplant","lower-right":[254,399],"upper-left":[138,196]},' \
               '{"object":"electronic device","lower-right":[382,465],"upper-left":[293,359]},{"object":"shelf",' \
               '"lower-right":[382,465],"upper-left":[293,359],"features":{"material":"wood","type":"bookshelf",' \
               '"compartments":"12","capacity":"100 books"}}],"memory":{"previously-visited-places":["dining room", "kitchen"]}}. ' \
               'Think step by step and generate the corresponding <output> and make sure that the <final-version> ' \
               'does not have references to "entities":'
    prompt = template + prompt
    print('Prompt:', prompt)
    print('Output:')
    print(ollama(prompt))


def do_free_input():
    prompt = input('Enter the prompt: ')
    print('Output:')
    print(ollama(prompt))


def print_menu():
    print('Options:')
    print('1. Mythology with Langchain')
    print('2. Why is the sky blue?')
    print('3. Object detection')
    print('4. Free input')
    print('5. Exit')
    return input('Pick an option (1-5) and press Enter: ')


if __name__ == "__main__":
    option = -1
    while option != 5:
        option = int(print_menu())
        if option == 1:
            do_mythology()
        elif option == 2:
            do_sky()
        elif option == 3:
            do_obj_detection()
        elif option == 4:
            do_free_input()
    quit()


