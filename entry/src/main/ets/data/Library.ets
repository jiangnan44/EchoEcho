import { byline } from '../article/ArticleTags';
import { readingScore, scoreLabel } from '../article/Readability';
import { ListeningDefaults } from '../playback/ListeningOptions';
import { removeRecording } from './Recording';
import { common } from '@kit.AbilityKit';
import { preferences, relationalStore } from '@kit.ArkData';
import { Block, Book, Story, errorMessage } from '../article/Article';
import { recentSearches } from '../article/DictionarySearch';
import { SavedWord, WordStorage } from '../article/WordBook';

const DICTIONARY_HISTORY = 'dictionaryHistory';

export class ReadingStyle {
  size: number = 19;
  spacing: number = 1.75;
}

export class Library implements WordStorage {
  private cacheDir: string = '';
  private database?: relationalStore.RdbStore;
  private settings?: preferences.Preferences;
  private historyRevision: number = 0;

  async open(context: common.UIAbilityContext): Promise<ReadingStyle> {
    try {
      const db = await relationalStore.getRdbStore(context, {
        name: 'EchoEcho.db', securityLevel: relationalStore.SecurityLevel.S1
      });
      if (db.version === 0) {
        await db.executeSql('CREATE TABLE IF NOT EXISTS articles (' +
          'id TEXT PRIMARY KEY, title TEXT NOT NULL, source TEXT NOT NULL, url TEXT, credit TEXT, terms TEXT, ' +
          'license TEXT, revision TEXT, words INTEGER, size INTEGER, savedAt INTEGER NOT NULL)');
        await db.executeSql('CREATE TABLE IF NOT EXISTS blocks (' +
          'articleId TEXT, ordinal INTEGER, body TEXT NOT NULL, heading INTEGER, PRIMARY KEY(articleId,ordinal))');
        await db.executeSql('CREATE TABLE IF NOT EXISTS progress (' +
          'articleId TEXT PRIMARY KEY, readAt INTEGER, listenAt INTEGER, savedAt INTEGER)');
        db.version = 1;
      }
      if (db.version === 1) {
        await db.executeSql('CREATE TABLE IF NOT EXISTS recordings (' +
          'articleId TEXT PRIMARY KEY, url TEXT NOT NULL, positionMs INTEGER NOT NULL)');
        db.version = 2;
      }
      if (db.version === 2) {
        // An interrupted upgrade can leave the new column in place before the version is written.
        const schema = await db.querySql('SELECT * FROM articles LIMIT 0');
        const added = schema.columnNames.includes('published');
        schema.close();
        if (!added) {
          await db.executeSql("ALTER TABLE articles ADD COLUMN published TEXT NOT NULL DEFAULT ''");
        }
        db.version = 3;
      }
      if (db.version === 3) {
        const schema = await db.querySql('SELECT * FROM articles LIMIT 0');
        const added = schema.columnNames.includes('ari');
        schema.close();
        if (!added) {
          await db.executeSql('ALTER TABLE articles ADD COLUMN ari REAL');
        }
        db.version = 4;
      }
      if (db.version === 4) {
        await db.executeSql('CREATE TABLE IF NOT EXISTS vocabulary (' +
          'id TEXT PRIMARY KEY, word TEXT NOT NULL, gloss TEXT NOT NULL, savedAt INTEGER NOT NULL, details TEXT NOT NULL)');
        db.version = 5;
      }
      this.cacheDir = context.cacheDir;
      this.database = db;
      this.settings = preferences.getPreferencesSync(context, { name: 'reading' });
      const style = new ReadingStyle();
      style.size = this.settings.getSync('size', style.size) as number;
      style.spacing = this.settings.getSync('spacing', style.spacing) as number;
      return style;
    } catch (error) {
      throw new Error(errorMessage(error as Error, '无法打开本机收藏库'));
    }
  }

  private listeningValue(key: string, fallback: number): number {
    try {
      const value = this.settings?.getSync(key, fallback);
      return typeof value === 'number' ? value : fallback;
    } catch {
      return fallback;
    }
  }

  loadListening(): ListeningDefaults {
    const defaults = new ListeningDefaults();
    return new ListeningDefaults(
      this.listeningValue('repeatCount', defaults.repeat),
      this.listeningValue('sleepMinutes', defaults.sleepMinutes),
      this.listeningValue('originalSpeed', defaults.speed)
    );
  }

  async saveListening(values: ListeningDefaults): Promise<void> {
    const settings = this.settings;
    if (!settings) {
      throw new Error('播放偏好尚未加载');
    }
    try {
      settings.putSync('repeatCount', values.repeat);
      settings.putSync('sleepMinutes', values.sleepMinutes);
      settings.putSync('originalSpeed', values.speed);
      await settings.flush();
    } catch (error) {
      throw new Error(errorMessage(error as Error, '无法保存播放偏好'));
    }
  }

  get dictionaryHistory(): string[] {
    try {
      const saved = this.settings?.getSync(DICTIONARY_HISTORY, [] as string[]);
      return Array.isArray(saved) ? recentSearches(saved as string[]) : [];
    } catch {
      return [];
    }
  }

  async saveDictionaryHistory(words: string[]): Promise<void> {
    const settings = this.settings;
    if (!settings) {
      throw new Error('阅读偏好尚未加载');
    }
    const previous = this.dictionaryHistory;
    const revision = ++this.historyRevision;
    try {
      if (words.length) {
        settings.putSync(DICTIONARY_HISTORY, words);
      } else {
        settings.deleteSync(DICTIONARY_HISTORY);
      }
      await settings.flush();
    } catch {
      // A later search or clear has already replaced this snapshot in the preferences cache.
      if (revision !== this.historyRevision) {
        return;
      }
      try {
        settings.putSync(DICTIONARY_HISTORY, previous);
      } catch {
        throw new Error('无法恢复搜索历史');
      }
      throw new Error('无法保存搜索历史');
    }
  }

  get onlineLookup(): boolean {
    try {
      return this.settings?.getSync('onlineLookup', false) === true;
    } catch {
      return false;
    }
  }

  async saveOnlineLookup(enabled: boolean): Promise<void> {
    const settings = this.settings;
    if (!settings) {
      throw new Error('阅读偏好尚未加载');
    }
    const previous = this.onlineLookup;
    try {
      settings.putSync('onlineLookup', enabled);
      await settings.flush();
    } catch {
      try {
        settings.putSync('onlineLookup', previous);
      } catch {
        throw new Error('无法恢复在线查词设置，请重新选择');
      }
      throw new Error('无法保存在线查词设置');
    }
  }

  get voicePreference(): string {
    try {
      return (this.settings?.getSync('englishVoice', '') as string) ?? '';
    } catch {
      return '';
    }
  }

  async saveVoice(key: string): Promise<void> {
    const settings = this.settings;
    if (!settings) {
      throw new Error('阅读偏好尚未加载');
    }
    const previous = this.voicePreference;
    try {
      settings.putSync('englishVoice', key);
      await settings.flush();
    } catch {
      try {
        settings.putSync('englishVoice', previous);
      } catch {
        throw new Error('无法恢复原来的音色，请重新选择');
      }
      throw new Error('无法保存朗读音色，请重试');
    }
  }

  async saveStyle(style: ReadingStyle): Promise<void> {
    try {
      if (this.settings) {
        this.settings.putSync('size', style.size);
        this.settings.putSync('spacing', style.spacing);
        await this.settings.flush();
      }
    } catch (error) {
      throw new Error(errorMessage(error as Error, '无法保存阅读偏好'));
    }
  }

  private db(): relationalStore.RdbStore {
    if (!this.database) {
      throw new Error('本机收藏库未打开');
    }
    return this.database;
  }

  async listWords(): Promise<SavedWord[]> {
    try {
      const rows = await this.db().querySql('SELECT word,gloss,savedAt FROM vocabulary ORDER BY savedAt DESC,id');
      const items: SavedWord[] = [];
      try {
        while (rows.goToNextRow()) {
          items.push(new SavedWord(rows.getString(0), rows.getString(1), rows.getLong(2)));
        }
        return items;
      } finally {
        rows.close();
      }
    } catch (error) {
      throw new Error(errorMessage(error as Error, '读取词语本失败'));
    }
  }

  async readWord(key: string): Promise<string> {
    try {
      const row = await this.db().querySql('SELECT details FROM vocabulary WHERE id=?', [key]);
      try {
        if (!row.goToFirstRow()) {
          throw new Error('词语已移除');
        }
        return row.getString(0);
      } finally {
        row.close();
      }
    } catch (error) {
      throw new Error(errorMessage(error as Error, '读取词条失败'));
    }
  }

  async writeWord(item: SavedWord, details: string): Promise<void> {
    try {
      await this.db().executeSql('INSERT OR REPLACE INTO vocabulary(id,word,gloss,savedAt,details) VALUES (?,?,?,?,?)',
        [item.key, item.word, item.gloss, item.savedAt, details]);
    } catch (error) {
      throw new Error(errorMessage(error as Error, '保存词条失败'));
    }
  }

  async removeWord(key: string): Promise<void> {
    try {
      await this.db().executeSql('DELETE FROM vocabulary WHERE id=?', [key]);
    } catch (error) {
      throw new Error(errorMessage(error as Error, '移除词条失败'));
    }
  }

  // Older favorites have no score. Use their saved paragraphs, without fetching a newer revision.
  private attempted = new Set<string>();

  private async fillScore(book: Book): Promise<void> {
    if (book.words < 50 || this.attempted.has(book.key)) {
      return;
    }
    this.attempted.add(book.key);
    try {
      const story = await this.find(book.key);
      if (story) {
        const score = readingScore(story.blocks);
        if (score !== undefined) {
          book.difficulty = scoreLabel(score);
          await this.db().executeSql('UPDATE articles SET ari=? WHERE id=? AND savedAt=? AND ari IS NULL',
            [score, story.key, story.savedAt]);
        }
      }
    } catch {
      // Missing optional metadata must not prevent opening the rest of the shelf.
      this.attempted.delete(book.key);
    }
  }

  async list(): Promise<Book[]> {
    try {
      const rows = await this.db().querySql('SELECT a.id,a.source,a.title,a.words,p.readAt,a.size,' +
        'a.credit,a.published,a.ari FROM articles a ' +
        'JOIN progress p ON a.id=p.articleId ORDER BY a.savedAt DESC,a.id DESC');
      const items: Book[] = [];
      try {
        while (rows.goToNextRow()) {
          const book = new Book(rows.getString(0), rows.getString(1), rows.getString(2),
            rows.getLong(3), rows.getLong(4), rows.getLong(5));
          book.author = byline(book.source, rows.getString(6));
          book.published = rows.getString(7);
          if (!rows.isColumnNull(8)) {
            book.difficulty = scoreLabel(rows.getDouble(8));
          }
          items.push(book);
        }
      } finally {
        rows.close();
      }
      for (const item of items) {
        if (!item.difficulty) {
          await this.fillScore(item);
        }
      }
      return items;
    } catch (error) {
      throw new Error(errorMessage(error as Error, '读取收藏列表失败'));
    }
  }

  async find(key: string): Promise<Story | undefined> {
    try {
      const row = await this.db().querySql('SELECT a.source,a.title,a.url,a.credit,a.license,a.terms,a.revision,' +
        'a.words,a.savedAt,p.readAt,p.listenAt,a.size,r.url,r.positionMs,a.published FROM articles a ' +
        'JOIN progress p ON a.id=p.articleId LEFT JOIN recordings r ON r.articleId=a.id WHERE a.id=?', [key]);
      const story = new Story();
      let size = 0;
      try {
        if (!row.goToFirstRow()) {
          return undefined;
        }
        story.key = key;
        story.source = row.getString(0);
        story.title = row.getString(1);
        story.url = row.getString(2);
        story.credit = row.getString(3);
        story.license = row.getString(4);
        story.terms = row.getString(5);
        story.revision = row.getString(6);
        story.words = row.getLong(7);
        story.savedAt = row.getLong(8);
        story.readAt = row.getLong(9);
        story.listenAt = row.getLong(10);
        size = row.getLong(11);
        story.published = row.getString(14);
        if (!row.isColumnNull(12)) {
          story.audioUrl = row.getString(12);
          story.audioMs = row.getLong(13);
        }
      } finally {
        row.close();
      }
      const blocks = await this.db().querySql('SELECT body,heading FROM blocks WHERE articleId=? ORDER BY ordinal', [key]);
      try {
        while (blocks.goToNextRow()) {
          story.blocks.push(new Block(blocks.getString(0), blocks.getLong(1) === 1));
        }
      } finally {
        blocks.close();
      }
      if (story.blocks.length !== size || size === 0) {
        throw new Error('本地文章不完整，请重新收藏。');
      }
      return story;
    } catch (error) {
      throw new Error(errorMessage(error as Error, '读取本地文章失败'));
    }
  }

  async save(story: Story): Promise<void> {
    try {
      if (!story.credit || !story.terms || !story.blocks.length) {
        throw new Error('正文或来源资料不完整，无法保存。');
      }
      const rows = story.blocks.map((block: Block, index: number): relationalStore.ValuesBucket => {
        return { articleId: story.key, ordinal: index, body: block.text, heading: block.heading ? 1 : 0 };
      });
      const savedAt = Date.now();
      const tx = await this.db().createTransaction();
      try {
        await tx.insert('articles', {
          id: story.key, title: story.title, source: story.source, url: story.url, credit: story.credit,
          license: story.license, terms: story.terms, revision: story.revision, words: story.words,
          size: rows.length, savedAt: savedAt, published: story.published, ari: readingScore(story.blocks) ?? null
        });
        if (await tx.batchInsert('blocks', rows) !== rows.length) {
          throw new Error('文章没有完整写入');
        }
        await tx.insert('progress', {
          articleId: story.key, savedAt: savedAt, readAt: story.readAt, listenAt: story.listenAt
        });
        if (story.audioUrl !== undefined) {
          await tx.insert('recordings', { articleId: story.key, url: story.audioUrl, positionMs: story.audioMs });
        }
        await tx.commit();
        story.savedAt = savedAt;
      } catch (err) {
        await tx.rollback();
        throw err as Error;
      }
    } catch (error) {
      throw new Error(errorMessage(error as Error, '收藏失败，请检查存储空间'));
    }
  }

  async remove(key: string): Promise<void> {
    try {
      const tx = await this.db().createTransaction();
      try {
        await tx.execute('DELETE FROM recordings WHERE articleId=?', [key]);
        await tx.execute('DELETE FROM progress WHERE articleId=?', [key]);
        await tx.execute('DELETE FROM blocks WHERE articleId=?', [key]);
        await tx.execute('DELETE FROM articles WHERE id=?', [key]);
        await tx.commit();
      } catch (err) {
        await tx.rollback();
        throw err as Error;
      }
      await removeRecording(this.cacheDir, key);
    } catch (error) {
      throw new Error(errorMessage(error as Error, '移除失败，请重试'));
    }
  }

  // A late checkpoint cannot touch a new collection of the same article.
  async checkpoint(story: Story): Promise<void> {
    try {
      if (story.savedAt) {
        await this.db().executeSql('UPDATE progress SET readAt=?,listenAt=? WHERE articleId=? AND savedAt=?',
          [story.readAt, story.listenAt, story.key, story.savedAt]);
        if (story.audioUrl !== undefined) {
          await this.db().executeSql('INSERT OR REPLACE INTO recordings(articleId,url,positionMs) ' +
            'SELECT id,?,? FROM articles WHERE id=? AND savedAt=?',
            [story.audioUrl, story.audioMs, story.key, story.savedAt]);
        }
      }
    } catch (error) {
      throw new Error(errorMessage(error as Error, '阅读进度保存失败'));
    }
  }
}
