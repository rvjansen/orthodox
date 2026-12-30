#include "keywords.h"
#ifdef HAVE_DSLSH
#include "dsl.h"
#include <condition_variable>
#include <thread>
#include <memory>
#endif
#include <algorithm>
#include <array>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

using namespace std;
namespace {
string upper(string_view text) {
    string s(text);
    for (char &c:s) if (c>='a' && c<='z') c -= 'a'-'A';
    return s;
}

struct Colour { int bg=-1, fg=-1; };
struct Rule {
    string token, end, escape;
    Colour colour;
    int column=0;
    bool fold=false;
};
using Rules = array<vector<Rule>,256>;
using Words = unordered_map<string,Colour>;
bool matches(string_view line, size_t i, const string &token, bool fold) {
    auto part=line.substr(i,token.size());
    return fold ? upper(part)==token : part==token;
}
bool escaped(string_view line, size_t i, const string &esc) {
    bool odd=false;
    if (!esc.empty())
        while (i>=esc.size() && line.substr(i-esc.size(),esc.size())==esc) {
            odd=!odd;
            i-=esc.size();
        }
    return odd;
}
size_t units(string_view text, bool utf16) {
    size_t n=0;
    for (unsigned char ch:text)
        if ((ch&192)!=128) n+=1+(utf16 && ch>=240);
    return n;
}
}

struct Profile {
    string backend="EPM";
    Words palette;

    void read(const string &path,const string &ext) {
        ifstream file(path);
        string line;
        while (getline(file,line)) {
            auto comment=line.find("//");
            if (comment!=string::npos) line.resize(comment);
            auto equals=line.find('=');
            if (equals==string::npos) continue;
            istringstream left(upper(line.substr(0,equals))),right(upper(line.substr(equals+1)));
            string command,key;
            if (!(left>>command>>key)) continue;
            if (command=="SYNTAX") {
                if (key.front()=='.') key.erase(0,1);
                string value;
                if (key==ext && right>>value && (value=="DSLSH" || value=="EPM" || value=="OFF"))
                    backend=value;
            } else if (command=="COLOUR" || command=="COLOR") {
                Colour c;
                if (!(right>>c.fg)) continue;
                right>>ws;
                if (!right.eof() && !(right>>c.bg)) continue;
                if (c.fg>=-1 && c.fg<=15 && c.bg>=-1 && c.bg<=15) palette[key]=c;
            }
        }
    }
};

#ifdef HAVE_DSLSH
// DSLSH counts Unicode scalars, the terminal uses scalar indices and
// NSTextView uses UTF-16. Keep source offsets through newline normalisation.
struct Snapshot {
    string input;
    vector<size_t> positions;
    const Words &palette;
    vector<ColourSpan> spans;

    Snapshot(const string &text,bool utf16,const Words &colours):palette(colours) {
        size_t offset=0;
        for (size_t i=0;i<text.size();++i) {
            unsigned char ch=text[i];
            if ((ch&192)!=128) {
                positions.push_back(offset);
                offset+=1+(utf16 && ch>=240);
            }
            if (ch=='\r') {
                if (i+1<text.size() && text[i+1]=='\n') { ++i; ++offset; }
                ch='\n';
            }
            input+=char(ch);
        }
        positions.push_back(offset);
    }

    static void token(void *ctx,const char *role,size_t pos,size_t length) {
        auto &s=*static_cast<Snapshot *>(ctx);
        if (pos>=s.positions.size()-1) return;
        auto found=s.palette.find(role);
        if (found==s.palette.end()) return;
        auto c=found->second;
        if (c.fg<0 && c.bg<0) return;
        size_t end=pos+min(length,s.positions.size()-1-pos);
        s.spans.push_back({s.positions[pos],s.positions[end]-s.positions[pos],c.bg,c.fg});
    }
};

// Keep the visible colours of unchanged text until the next parse arrives.
// Find a single replacement bounded by whole UTF-8 scalars, then map its
// edges into the editor's coordinate system (code points or UTF-16).
static void shift_spans(vector<ColourSpan> &spans,string_view before,string_view after,bool wide) {
    size_t first=0,oldEnd=before.size(),newEnd=after.size();
    while (first<oldEnd && first<newEnd && before[first]==after[first]) ++first;
    while (first && first<oldEnd && (before[first]&192)==128) --first;
    while (oldEnd>first && newEnd>first && before[oldEnd-1]==after[newEnd-1]) {
        --oldEnd;
        --newEnd;
    }
    while (oldEnd<before.size() && (before[oldEnd]&192)==128) {
        ++oldEnd;
        ++newEnd;
    }
    const size_t left=units(before.substr(0,first),wide);
    const size_t oldRight=left+units(before.substr(first,oldEnd-first),wide);
    const size_t newRight=left+units(after.substr(first,newEnd-first),wide);
    for (auto &span:spans) {
        size_t end=span.start+span.length;
        if (end<=left) continue;
        if (span.start>=oldRight) {
            span.start=newRight+(span.start-oldRight);
            continue;
        }
        // A change inside a token inherits its colour. Clip partial tokens
        // at the edit boundaries and discard fully replaced ones.
        if (end<=oldRight) end=left;
        else end=newRight+(end-oldRight);
        if (span.start>=left) span.start=newRight;
        span.length=end>span.start ? end-span.start : 0;
    }
    spans.erase(remove_if(spans.begin(),spans.end(),
                          [](const ColourSpan &s){return s.length==0;}),spans.end());
}

// One persistent server per document. Intermediate edits are coalesced.
// Only results belonging to the exact current snapshot reach a renderer.
class Service {
    Words palette;
    mutex lock;
    condition_variable changed;
    string latest;
    size_t revision=0;
    bool stop=false,wide=false,ready=false,failed=false,displayed=false;
    vector<ColourSpan> result;
    Parser *parser=nullptr;
    thread worker;

    void loop() {
        unique_lock<mutex> guard(lock);
        size_t handled=0;
        while (!stop) {
            changed.wait(guard,[&]{return stop || revision!=handled;});
            if (stop) break;
            handled=revision;
            if (changed.wait_for(guard,chrono::milliseconds(80),[&]{return stop || revision!=handled;}))
                continue;
            string source=latest;
            bool utf16=wide;
            guard.unlock();
            Snapshot snapshot(source,utf16,palette);
            if (!parser) {
                auto p=parser_open(NEPM_RXC);
                guard.lock();
                parser=p;
                if (stop) break;
                guard.unlock();
            }
            bool ok=parser && parser_scan(parser,snapshot.input.c_str(),Snapshot::token,&snapshot);
            guard.lock();
            if (!ok) { failed=true; break; }
            if (handled==revision) {
                result=std::move(snapshot.spans);
                ready=true;
            }
        }
        auto p=parser;
        parser=nullptr;
        guard.unlock();
        parser_close(p);
    }
public:
    explicit Service(const Words &colours):palette(colours),worker([this]{loop();}) {}
    ~Service() {
        {
            lock_guard<mutex> guard(lock);
            stop=true;
            if (parser) parser_interrupt(parser);
            changed.notify_one();
        }
        worker.join();
    }
    int status() {
        lock_guard<mutex> guard(lock);
        if (failed) return -1;
        return ready ? 2 : 1;
    }
    bool scan(string_view text,bool utf16,vector<ColourSpan> &out) {
        lock_guard<mutex> guard(lock);
        if (failed) return false;
        if (revision==0 || text!=latest || wide!=utf16) {
            if (wide!=utf16) displayed=false;
            if (displayed) shift_spans(out,latest,text,wide);
            latest=text;
            wide=utf16;
            ready=false;
            ++revision;
            changed.notify_one();
        }
        if (ready) {
            out=result;
            displayed=true;
        }
        return displayed;
    }
};
#endif

struct KeywordSet {
    bool dsl=false;
#ifdef HAVE_DSLSH
    unique_ptr<Service> service;
#endif
    string mode;
    Words exact, folded;
    Rules delimiters, specials;
    array<bool,256> charset{};
    unordered_map<char,Colour> breaks, ends;
    vector<ColourSpan> spans;
    Colour numbers;
    bool hasCharset=false;

    bool load(const string &path) {
        ifstream file(path);
        if (!file) return false;
        string line,section,marker;
        while (getline(file,line)) {
            if (line.compare(0,3,"\xef\xbb\xbf")==0) line.erase(0,3);
            if (!line.empty() && line.back()=='\r') line.pop_back();
            if (line.empty()) continue;
            if (marker.empty()) {
                size_t n=1;
                while (n<line.size() && (line[n]&192)==128) ++n;
                marker=line.substr(0,n);
            }
            if (line.compare(0,marker.size(),marker)==0) {
                if (line.size()>marker.size() && line[marker.size()]!=' ' && line[marker.size()]!='\t') {
                    istringstream topic(line.substr(marker.size()));
                    topic>>section;
                    section=upper(section);
                }
                continue;
            }
            istringstream fields(line);
            Rule r;
            if (!(fields>>r.token)) continue;
            if (section=="CHARSET") {
                hasCharset=true;
                for (unsigned char ch:line) if (ch>32 && ch<128) charset[ch]=true;
                continue;
            }
            auto &c=r.colour;
            if (section=="BREAK" || section=="BREAKCHAR" || section=="END" || section=="ENDCHAR") {
                if (!(fields>>c.bg>>c.fg)) c={};
                if (c.bg>=-1 && c.bg<=15 && c.fg>=-1 && c.fg<=15)
                    (section[0]=='B'?breaks:ends)[r.token[0]]=c;
                continue;
            }
            if (!(fields>>c.bg>>c.fg) || c.bg < -1 || c.bg>15 || c.fg < -1 || c.fg>15) continue;
            if (section=="KEYWORDS") exact[r.token]=c;
            else if (section=="INSENSITIVE") folded[upper(r.token)]=c;
            else if (section=="NUMBERS") numbers=c;
            else if (section=="DELIM" || section=="DELIMI" || section=="SPECIAL" || section=="SPECIALI") {
                fields>>r.end>>r.escape>>r.column;
                if (r.end==marker) r.end.clear();
                if (r.escape==marker) r.escape.clear();
                r.fold=section.back()=='I';
                if (r.fold) { r.token=upper(r.token); r.end=upper(r.end); }
                auto &rules=section[0]=='D'?delimiters:specials;
                rules[(unsigned char)upper(r.token)[0]].push_back(r);
            }
        }
        return true;
    }

    bool commentRule(const Rule &r) const {
        return r.end.empty() || (r.token=="/*" && r.end=="*/") ||
               (mode=="SIM" && r.end==";" && (r.token=="!" || r.token=="COMMENT"));
    }

    // LPEX FONT indices from the OS/2 language load macros. Keep EPM table
    // matching and change only how the recognised token classes are drawn.
    bool lpex=false;
    void configureLpex() {
        lpex=true;
        const bool rexx=mode=="REXX";
        const bool fortran=mode=="F90" || mode=="FOR";
        int literal=rexx ? 0 : fortran ? 6 : (mode=="PAS" || mode=="PLI") ? 2 : 5;
        numbers={-1,fortran ? 1 : mode=="CBL" ? 5 : 4};
        for (auto *words:{&exact,&folded})
            for (auto &[word,colour]:*words)
                colour={-1,9};
        for (auto &bucket:delimiters)
            for (auto &rule:bucket) {
                bool comment=commentRule(rule);
                rule.colour={-1,comment ? 3 : literal};
            }
        for (auto &bucket:specials)
            for (auto &rule:bucket) rule.colour={-1,0};
        for (auto *chars:{&breaks,&ends})
            for (auto &[ch,colour]:*chars) colour={-1,0};
        if (mode=="C") charset['#']=true;
        if (rexx || fortran) {
            for (char quote:{'\'', '"'}) {
                auto &rules=delimiters[quote];
                if (rules.empty()) rules.push_back({string(1,quote),string(1,quote),"",{-1,literal}});
            }
        }
    }

    void scan(string_view text, bool utf16) {
        spans.clear();
        // Track the byte and editor offsets together, including uncoloured gaps.
        size_t last=0,offset=0;
        auto emit=[&](size_t a,size_t b,Colour c) {
            if (a>=b || (c.bg<0 && c.fg<0)) return;
            offset+=units(text.substr(last,a-last),utf16);
            auto count=units(text.substr(a,b-a),utf16);
            spans.push_back({offset,count,c.bg,c.fg});
            last=b;
            offset+=count;
        };
        bool multiline=false, afterEnd=false;
        const bool simula=mode=="SIM";
        for (size_t base=0;base<text.size();) {
            size_t newline=text.find_first_of("\r\n",base);
            auto s=text.substr(base,newline-base);
            size_t n=s.size();
            for (size_t i=0;i<n;) {
                unsigned char ch=s[i];
                unsigned char key=(ch>='a' && ch<='z') ? ch-32 : ch;
                // A legacy single-byte symbol must never match inside a UTF-8 scalar.
                if ((ch&192)==128) { ++i; continue; }
                size_t start=i;
                if (afterEnd) {
                    // An END annotation stops before a separator or enclosing clause.
                    while (i<n) {
                        if (s[i]==';' || s[i]=='$') { afterEnd=false; break; }
                        if (s[i]=='!' || s[i]=='%') break;
                        if (!charset[(unsigned char)s[i]]) { ++i; continue; }
                        size_t j=i+1;
                        while (j<n && charset[(unsigned char)s[j]]) ++j;
                        auto word=upper(s.substr(i,j-i));
                        if (word=="COMMENT") break;
                        if (word=="END" || word=="ELSE" || word=="WHEN" || word=="OTHERWISE") {
                            afterEnd=false;
                            break;
                        }
                        i=j;
                    }
                    if (i!=start) {
                        if (!delimiters['!'].empty()) emit(base+start,base+i,delimiters['!'].front().colour);
                        continue;
                    }
                }
                if (simula && ((ch>='0' && ch<='9') || (ch=='.' && i+1<n && s[i+1]>='0' && s[i+1]<='9'))) {
                    auto digits=[&] { while (i<n && s[i]>='0' && s[i]<='9') ++i; };
                    digits();
                    if (i<n && s[i]=='.') { ++i; digits(); }
                    if (i<n && s[i]=='&') {
                        size_t exponent=i++;
                        if (i<n && s[i]=='&') ++i;
                        if (i<n && (s[i]=='+' || s[i]=='-')) ++i;
                        size_t first=i;
                        digits();
                        if (first==i) i=exponent;
                    }
                    emit(base+start,base+i,numbers);
                    continue;
                }
                for (const Rule &r:delimiters[key]) {
                    if (!matches(s,i,r.token,r.fold) || escaped(s,i,r.escape)) continue;
                    if (r.column>0 && units(s.substr(0,i),false)+1!=size_t(r.column)) continue;
                    size_t end=i+r.token.size();
                    if (simula && r.end==";" && commentRule(r)) {
                        if (r.token=="COMMENT" && end<n && charset[(unsigned char)s[end]]) continue;
                        auto finish=text.find_first_of(";$",base+end);
                        size_t stop=finish==string_view::npos ? text.size() : finish+1;
                        emit(base+i,stop,r.colour);
                        base=stop;
                        afterEnd=false;
                        multiline=true;
                        break;
                    }
                    if (r.end.empty()) end=n;
                    else {
                        while (end<n && (!matches(s,end,r.end,r.fold) || escaped(s,end,r.escape))) ++end;
                        if (end==n) {
                            if (r.token!="/*" || r.end!="*/") continue;
                            // Carry C-style comments across lines, including a scrolled viewport.
                            auto finish=text.find("*/",base+i+2);
                            size_t stop=finish==string_view::npos ? text.size() : finish+2;
                            emit(base+i,stop,r.colour);
                            base=stop;
                            multiline=true;
                            break;
                        }
                        end+=r.end.size();
                    }
                    auto colour=r.colour;
                    if (lpex && mode=="REXX" && (ch=='\'' || ch=='"') && end<n &&
                        (s[end]=='x' || s[end]=='X') && (end+1==n || !charset[(unsigned char)s[end+1]])) {
                        ++end;
                        colour=numbers;
                    }
                    emit(base+i,base+end,colour);
                    i=end;
                    break;
                }
                if (multiline) break;
                if (i!=start) continue;
                for (const Rule &r:specials[key]) {
                    if (matches(s,i,r.token,r.fold)) {
                        i+=r.token.size();
                        emit(base+start,base+i,r.colour);
                        break;
                    }
                }
                if (i!=start) continue;
                if (!charset[ch]) { ++i; continue; }
                while (++i<n && charset[(unsigned char)s[i]] && !ends.count(s[i-1]) && !breaks.count(s[i])) {
                    unsigned char next=s[i];
                    if (next>='a' && next<='z') next-='a'-'A';
                    const auto &bucket=specials[next];
                    if (any_of(bucket.begin(),bucket.end(),[&](const Rule &r) {
                        return matches(s,i,r.token,r.fold);
                    })) break;
                }
                string word(s.substr(start,i-start));
                if (simula && upper(word)=="END") afterEnd=true;
                Colour c;
                auto it=exact.find(word);
                if (it!=exact.end()) c=it->second;
                else if (auto f=folded.find(upper(word));f!=folded.end()) c=f->second;
                else if (word.find_first_not_of("0123456789")==string::npos) c=numbers;
                if (lpex) {
                    if (mode=="REXX") {
                        if (i<n && s[i]==':' && (i+1==n || s[i+1]!=':')) c={LPEX_UNDERLINE,9};
                        else if (c.fg<0) c={-1,1};
                    } else if (mode=="C") {
                        if (word.front()=='#') c={LPEX_UNDERLINE,9};
                        else if (c.fg==9 && i<n && s[i]=='(' && word!="if" && word!="while"
                                 && word!="switch" && word!="for" && word!="sizeof") c={-1,1};
                    } else if (mode=="F90" && c.fg<0) c={-1,2};
                }
                size_t finish=i;
                auto first=breaks.find(word.front()), end=ends.find(word.back());
                if (first!=breaks.end() && (first->second.bg>=0 || first->second.fg>=0)) {
                    emit(base+start,base+start+1,first->second);
                    ++start;
                }
                if (start<i && end!=ends.end() && (end->second.bg>=0 || end->second.fg>=0)) --finish;
                emit(base+start,base+finish,c);
                if (finish<i) emit(base+finish,base+i,end->second);
            }
            if (multiline) { multiline=false; continue; }
            if (newline==string_view::npos) break;
            base=newline+1;
        }
    }
};

static KeywordSet *open_set(const char *root,const char *name,bool lpex) {
    string file=upper(name),dir=root;
    auto dot=file.rfind('.');
    string ext=file.empty()?"CMD":dot==string::npos?"":file.substr(dot+1);
    if (file=="MAKEFILE" || file=="GNUMAKEFILE") ext="MAK";
    static const unordered_map<string,string> aliases={
        {"SIMULA","SIM"},{"REXX","CMD"},{"REX","CMD"},{"RX","CMD"},{"X","CMD"},{"ERX","CMD"},
        {"CREXX","CMD"},{"H","C"},{"CPP","C"},{"HPP","C"},{"CC","C"},{"JAVA","JAV"},
        {"HTML","HTM"},{"MK","MAK"},{"ADB","ADA"},{"ADS","ADA"},{"F95","F90"},{"PM","PL"}
    };
    vector<string> dirs;
    auto home=getenv("HOME");
#ifdef _WIN32
    if (!home || !*home) home=getenv("USERPROFILE");
    const char pathSeparator=';';
#else
    const char pathSeparator=':';
#endif
    if (home) dirs.push_back(string(home)+"/.nepm/keywords");
    dirs.push_back(dir+"/keywords");
    if (auto path=getenv("EPMPATH")) {
        istringstream paths(path);
        string folder;
        while (getline(paths,folder,pathSeparator)) if (!folder.empty()) dirs.push_back(folder);
    }
    dirs.push_back(dir+"/orig");
    dirs.push_back(dir+"/keywords/defaults");
    if (ext.empty() || ext.find('/')!=string::npos) return nullptr;
    Profile profile;
    profile.read(dir+"/nepm.pro",ext);
    if (home) profile.read(string(home)+"/.nepm.pro",ext);
    if (profile.backend=="OFF") return nullptr;
    if (lpex) {
        profile.palette={{"COMMENT",{-1,3}},{"STRING",{-1,0}},{"NUMBER",{-1,4}},
                         {"KEYWORD",{-1,9}},{"DIRECTIVE",{LPEX_UNDERLINE,9}},{"OPERATOR",{-1,0}},
                         {"FUNCTION",{-1,1}},{"TYPE",{-1,9}},{"CONSTANT",{-1,4}},
                         {"IDENTIFIER",{-1,1}},{"LABEL",{LPEX_UNDERLINE,9}},{"ERROR",{12,15}}};
    }
    auto set=new KeywordSet;
    set->dsl=profile.backend=="DSLSH";
#ifdef HAVE_DSLSH
    if (set->dsl) set->service=make_unique<Service>(profile.palette);
#endif
    for (auto &folder:dirs) {
        auto alias=aliases.find(ext);
        string mode=ext;
        if (!set->load(folder+"/EPMKWDS."+ext)) {
            if (alias==aliases.end() || !set->load(folder+"/EPMKWDS."+alias->second)) continue;
            mode=alias->second;
        }
        if (mode=="CMD" && folder==dir+"/orig") set->load(dir+"/keywords/defaults/crexx.extra");
        set->mode=mode=="CMD"?"REXX":mode;
        // In the supplied EPM tables, open-ended delimiters and /* ... */
        // identify comments. Keep user-supplied tables' explicit colours.
        auto comment=profile.palette.find("COMMENT");
        if (comment!=profile.palette.end() && (folder==dir+"/orig" || folder==dir+"/keywords/defaults")) {
            for (auto &bucket:set->delimiters)
                for (auto &rule:bucket)
                    if (set->commentRule(rule))
                        rule.colour=comment->second;
        }
        if (!set->hasCharset)
            for (unsigned char ch:string("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789"))
                set->charset[ch]=true;
        if (lpex) set->configureLpex();
        for (auto rules:{&set->delimiters,&set->specials})
            for (auto &bucket:*rules)
                stable_sort(bucket.begin(),bucket.end(),[](auto &a,auto &b){return a.token.size()>b.token.size();});
        return set;
    }
    if (set->dsl) {
        set->mode=ext;
        return set;
    }
    delete set;
    return nullptr;
}
KeywordSet *keywords_open(const char *root,const char *name) { return open_set(root,name,false); }
KeywordSet *keywords_open_lpex(const char *root,const char *name) { return open_set(root,name,true); }
int keywords_status(KeywordSet *set) {
    if (!set || !set->dsl) return 0;
#ifdef HAVE_DSLSH
    return set->service->status();
#else
    return -1;
#endif
}
void keywords_close(KeywordSet *set) { delete set; }
const char *keywords_mode(const KeywordSet *set) {
    if (!set) return "Text";
    return set->mode=="SIM" ? "Simula 67" : set->mode.c_str();
}
const ColourSpan *keywords_scan(KeywordSet *set,const char *text,size_t bytes,int utf16,size_t *count) {
#ifdef HAVE_DSLSH
    if (!set->service || !set->service->scan(string_view(text,bytes),utf16,set->spans))
#endif
        set->scan(string_view(text,bytes),utf16);
    *count=set->spans.size();
    return set->spans.data();
}

#include "line_filter.inc"
