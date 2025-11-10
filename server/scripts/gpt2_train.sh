#!/bin/bash
#execute: sh gpt2_train.sh -t train_navigation.txt -s test_navigation.txt -f navigation -c 2 -x navigation


GPT2_MODEL=gpt2  # gpt2 for small, gpt2-medium for medium model
while getopts p:d:i:s:t:f:c:x: flag
do
    case "${flag}" in
        t) train_file=${OPTARG};;
        d) domain=${OPTARG};;
        i) id=${OPTARG};;
        s) test_file=${OPTARG};;
        f) folder=${OPTARG};;
	c) cuda=${OPTARG};;
	x) scenario=${OPTARG};;
    esac
done

#echo "Cleaning data up...."
#python3 cleanup.py --prefix $prefix --do_eval yes


echo "Fine tuning the model..."
train_file=data/train/$train_file
test_file=data/test/$test_file
output_folder=models/output_$folder
test_folder=results/$folder

cd ..
CUDA_VISIBLE_DEVICES=$cuda python3 gpt2_train.py \
    --output_dir=$output_folder \
    --model_type=gpt2 \
    --model_name_or_path=$GPT2_MODEL \
    --do_train \
    --train_file=$train_file \
    --per_device_eval_batch_size=1\
    --per_device_train_batch_size=1\
    --save_steps=5000\
    --save_total_limit=1\
    --num_train_epochs=4\
    --dataset_batch_size=100\
    --scenario=$scenario
#    --block_size=500


#echo "press enter to continue with model execution..."
#read varname


#if [ ! -d ~/tbd-conversational/server/dstc8/$test_folder ]; then
#  mkdir -p ~/tbd-conversational/server/dstc8/$test_folder;
#fi
#
#echo "evaluating the model..."
#CUDA_VISIBLE_DEVICES=$cuda python3 run_generation.py \
#        --model_type=gpt2 \
#        --model_name_or_path=$output_folder \
#        --length=500 \
#        --top_k=50 \
#        --top_p=0.95 \
#        --temperature=0.2\
#        --test_folder=$test_folder\
#        --test_file_json=$test_file\
#	    --scenario=$scenario\
#        # --use_onnx

