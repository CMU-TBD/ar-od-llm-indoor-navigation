while getopts f: flag
do
    case "${flag}" in
        f) folder=${OPTARG};;
    esac
done

output_folder=../models/$folder
onnx_path=$output_folder.onnx

if [ ! -d ~/tbd-aug-reality-conversational/conv/$output_folder ]; then
  mkdir -p ~/tbd-aug-reality-conversational/conv/$output_folder;
fi

if ! test -f "$onnx_path"; then
  echo "generating onnx model"
  python3 -m onnxruntime.transformers.convert_to_onnx -m $output_folder  --output $onnx_path -o -p fp32|fp16|int8
fi