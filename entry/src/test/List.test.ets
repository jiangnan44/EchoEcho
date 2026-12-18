import wordBookTest from './WordBook.test';
import dictionarySearchTest from './DictionarySearch.test';
import onlineLookupTest from './OnlineLookup.test';
import pronunciationTest from './Pronunciation.test';
import lookupTest from './Lookup.test';
import searchOptionsTest from './SearchOptions.test';
import interactionTest from './Interaction.test';
import coriAudioTest from './CoriAudio.test';
import articleLabelsTest from './ArticleLabels.test';
import voaSearchTest from './VoaSearch.test';
import voiceCatalogTest from './VoiceCatalog.test';
import playbackPhaseTest from './PlaybackPhase.test';
import listeningOptionsTest from './ListeningOptions.test';
import articleTest from './Article.test';
import localUnitTest from './LocalUnit.test';

export default function testsuite() {
  localUnitTest();
  lookupTest();
  dictionarySearchTest();
  wordBookTest();
  onlineLookupTest();
  pronunciationTest();
  interactionTest();
  searchOptionsTest();
  articleTest();
  voaSearchTest();
  articleLabelsTest();
  listeningOptionsTest();
  playbackPhaseTest();
  voiceCatalogTest();
  coriAudioTest();
}
