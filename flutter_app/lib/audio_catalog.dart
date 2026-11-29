import 'dart:math';

const callers = {
  'classic/adult/au-en/lance': 'Classic · Lance (adult)',
  'classic/child/au-en/joseph': 'Classic · Joseph (child)',
  'classic/child/au-en/theodore': 'Classic · Theodore (child)',
  'traditional/adult/au-en/lance': 'Traditional · Lance (adult)',
};
const alternativeNumbers = {7, 11, 13, 22, 25, 33, 44, 55, 66, 69, 77, 80, 88, 90};

String recordingFor(int number, String caller, bool alternatives, Random random) {
  final alternate = caller.startsWith('traditional/') && alternatives &&
      alternativeNumbers.contains(number) && random.nextBool();
  final folder = alternate ? 'traditional-alt/adult/au-en/lance' : caller;
  return 'audio/$folder/${number.toString().padLeft(2, '0')}.mp3';
}
