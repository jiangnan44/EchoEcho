import { describe, expect, it } from '@ohos/hypium';
import { Block, Source, Story } from '../main/ets/article/Article';
import { sentences, wikiBlocks } from '../main/ets/article/Text';
import { canUseRecording, isMp3 } from '../main/ets/data/Recording';
import { feedItems, isVoaMp3, parseLesson } from '../main/ets/data/Markup';

export default function articleTest() {
  describe('Article', () => {
    it('omitsReferencesWithoutDroppingTheNextSection', 0, () => {
      const blocks = wikiBlocks('Lead\n== References. ==\nSource\n=== Links ===\nURL\n== Other information ==\nText about references.\n== Other websites ==\nMore links');
      expect(blocks.length).assertEqual(3);
      expect(blocks[1].heading).assertTrue();
      expect(blocks[2].text).assertEqual('Text about references.');
    });
    it('tracksQuotedSentencesAndDecimalsByOffset', 0, () => {
      const original = 'Dr. Lee said, “It costs 3.14.” I can’t wait! One more';
      const queue = sentences([new Block('Title', true), new Block(original)]);
      expect(queue.length).assertEqual(3);
      expect(queue[0].block).assertEqual(1);
      expect(original.slice(queue[0].start, queue[0].end)).assertEqual('Dr. Lee said, “It costs 3.14.”');
      expect(original.slice(queue[1].start, queue[1].end)).assertEqual('I can’t wait!');
      expect(original.slice(queue[2].start, queue[2].end)).assertEqual('One more');
    });
    it('limitsOversizedSentencesWithoutBreakingSurrogatePairs', 0, () => {
      const line = 'a'.repeat(499) + '🌊' + 'b'.repeat(510);
      const queue = sentences([new Block(line)]);
      expect(queue[0].end).assertEqual(499);
      expect(queue.map(s => line.slice(s.start, s.end)).join('')).assertEqual(line);
    });
    it('restrictsFeedLinksToLessonHost', 0, () => {
      const rss = '<rss><channel><item><title>Words &amp; letters</title><description>A lesson.</description>' +
        '<link>https://learningenglish.voanews.com/a/words/123.html</link></item>' +
        '<item><title>Elsewhere</title><description>Offsite.</description><link>https://example.org/a/other/12.html</link></item></channel></rss>';
      const hits = feedItems(rss);
      expect(hits.length).assertEqual(1);
      expect(hits[0].title).assertEqual('Words & letters');
      expect(hits[0].remoteId).assertEqual('123');
    });
    it('skipsAudioOnlyAndDuplicateTitles', 0, () => {
      const base = 'https://learningenglish.voanews.com/a/topic/';
      const xml = '<rss><channel><item><title>One</title><link>' + base + '1.html</link></item>' +
        '<item><title>Two</title><description>A</description><link>' + base + '2.html</link></item>' +
        '<item><title>Two</title><description>B</description><link>' + base + '3.html</link></item></channel></rss>';
      const hits = feedItems(xml);
      expect(hits.length).assertEqual(1);
      expect(hits[0].remoteId).assertEqual('2');
    });
    it('usesOnlyVisibleParagraphsFromTheLesson', 0, () => {
      const blocks = parseLesson('<p>Header</p><div id="article-content"><div class="wsw__embed"><p>Play</p></div>' +
        '<p>The <b>sea</b> &amp; the sky.</p><script>noise</script><p>Second</p></div><p>Footer</p>').blocks;
      expect(blocks.length).assertEqual(2);
      expect(blocks[0].text).assertEqual('The sea & the sky.');
      expect(blocks[1].text).assertEqual('Second');
    });
    it('selectsOnlyTheFirstEmbeddedLessonTrack', 0, () => {
      const base = 'https://voa-audio.voanews.eu/vle/2025/03/07/';
      const player = '<div class="wsw__embed"><div class="media-pholder media-pholder--audio">';
      const end = '</div></div>';
      const other = player + '<audio src="' + base + 'other.mp3"></audio>' + end;
      const lesson = parseLesson(other + '<div id="article-content">' + player +
        '<audio><source src="' + base + 'main_hq.mp3"></audio>' +
        '<a href="' + base + 'main.mp3?download=1">64 kbps</a><p>Play</p>' + end +
        '<p>Lesson text.</p>' + other + '</div>');
      expect(lesson.audioUrl).assertEqual(base + 'main.mp3?download=1');
      expect(lesson.blocks.length).assertEqual(1);
      expect(lesson.blocks[0].text).assertEqual('Lesson text.');
    });
    it('ignoresUnrelatedLinksAndKeepsLessonsWithoutAudio', 0, () => {
      const lesson = parseLesson('<div id="article-content"><a href="https://voa-audio.voanews.eu/vle/other.mp3">' +
        'More</a><p>Text only.</p></div>');
      expect(lesson.audioUrl).assertEqual('');
      expect(lesson.blocks[0].text).assertEqual('Text only.');
    });
    it('restrictsRecordingsToVoaLearningEnglish', 0, () => {
      const url = 'https://voa-audio.voanews.eu/vle/track.mp3';
      expect(isVoaMp3(url)).assertTrue();
      expect(isVoaMp3(url.replace('https:', 'http:'))).assertFalse();
      expect(isVoaMp3(url.replace('.eu/', '.eu.example.org/'))).assertFalse();
      expect(isVoaMp3(url.replace('vle/', 'vle/../'))).assertFalse();
      expect(isVoaMp3(url.replace('vle/', 'other/'))).assertFalse();
      expect(isVoaMp3(url + '?redirect=example.org')).assertFalse();
    });
    it('looksUpLegacyVoaOnlyAndSkipsKnownMissingTracks', 0, () => {
      const story = new Story();
      story.source = Source.Simple;
      expect(canUseRecording(story)).assertFalse();
      story.source = Source.VOA;
      expect(canUseRecording(story)).assertTrue();
      story.audioUrl = '';
      expect(canUseRecording(story)).assertFalse();
      story.audioUrl = 'https://voa-audio.voanews.eu/vle/main.mp3';
      expect(canUseRecording(story)).assertTrue();
      story.source = Source.English;
      expect(canUseRecording(story)).assertFalse();
    });
    it('rejectsHtmlAndShortResponsesBeforeCaching', 0, () => {
      const buffer = new ArrayBuffer(2048);
      const bytes = new Uint8Array(buffer);
      bytes.set([60, 104, 116, 109, 108, 62]);
      expect(isMp3(buffer)).assertFalse();
      bytes.set([0x49, 0x44, 0x33]);
      expect(isMp3(buffer)).assertTrue();
      expect(isMp3(buffer.slice(0, 8))).assertFalse();
      bytes.set([0xff, 0xfb]);
      expect(isMp3(buffer)).assertTrue();
    });
    it('rejectsIncompleteText', 0, () => {
      const story = new Story();
      let rejected = false;
      try {
        story.setBody([new Block('Title', true)]);
      } catch {
        rejected = true;
      }
      expect(rejected).assertTrue();
      expect(story.blocks.length).assertEqual(0);
    });
  });
}
