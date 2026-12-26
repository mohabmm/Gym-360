int mutActive = 0;
bool mutRecording = false;
final Set<int> mutHits = {};
bool mutOn(int id) {
  if (mutRecording) mutHits.add(id);
  return mutActive == id;
}
