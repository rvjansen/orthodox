// Shared by the terminal plugin and the three graphical hosts. A mask has
// one byte per physical record. A final newline does not add a phantom row.
namespace {
struct Record {
    string_view body, ending;
};

vector<Record> records(string_view text) {
    vector<Record> lines;
    while (!text.empty()) {
        auto n = text.find_first_of("\r\n");
        if (n == text.npos) {
            lines.push_back({text, {}});
            break;
        }
        size_t width = text.substr(n, 2) == "\r\n" ? 2 : 1;
        lines.push_back({text.substr(0, n), text.substr(n, width)});
        text.remove_prefix(n + width);
    }
    return lines;
}

string_view trimLineArg(string_view s) {
    auto first = s.find_first_not_of(" \t");
    if (first == s.npos) return {};
    return s.substr(first, s.find_last_not_of(" \t") - first + 1);
}

// Translate a one-based display row (including shadows) to a record index.
size_t recordAt(string_view mask, int row) {
    size_t i = 0;
    while (i < mask.size() && --row > 0) {
        if (mask[i++] == '-') while (i < mask.size() && mask[i] == '-') ++i;
    }
    return i;
}

size_t lineMatch(string_view line, string_view needle, const string &flags, size_t start = 0) {
    auto word = [](unsigned char ch) {
        return (ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
               (ch >= '0' && ch <= '9') || ch == '_' || ch >= 128;
    };
    for (size_t p = line.find(needle,start); p != line.npos; p = line.find(needle, p+1)) {
        auto end = p + needle.size();
        if (flags.find('F') != string::npos && p) return line.npos;
        if (flags.find('L') != string::npos && end != line.size()) continue;
        if (flags.find('S') != string::npos &&
            ((p && word(line[p-1])) || (end < line.size() && word(line[end])))) continue;
        return p;
    }
    return line.npos;
}

// CHANGE works on the original records. Never search shadow labels or
// inserted text, and keep each record's original line ending.
string changeLines(const vector<Record> &lines, string_view mask, string_view arg, size_t at) {
    if (arg.empty() || arg.find_first_of("\r\n") != arg.npos)
        return "EUse CHANGE /old/new/ or CHANGE 'old' 'new' ALL";
    char d = arg.front();
    string_view before, after;
    string flags;
    if (d == '\'' || d == '"') {
        // ISPF form. A quote followed by whitespace and the next opening
        // quote separates the two literals. Embedded quotes stay literal.
        size_t sep = 1;
        string_view rest;
        for (; sep < arg.size(); ++sep) {
            if (arg[sep] != d || sep+1 == arg.size() || (arg[sep+1] != ' ' && arg[sep+1] != '\t')) continue;
            rest = trimLineArg(arg.substr(sep+1));
            if (!rest.empty() && (rest.front() == '\'' || rest.front() == '"')) break;
        }
        if (sep == arg.size()) return "EExpected two quoted strings";
        auto end = rest.rfind(rest.front());
        if (!end) return "EMissing closing quote";
        before = arg.substr(1,sep-1);
        after = rest.substr(1,end-1);
        flags = upper(trimLineArg(rest.substr(end+1)));
    } else {
        auto sep = arg.find(d,1), end = arg.rfind(d);
        if (sep == arg.npos || sep == end || static_cast<unsigned char>(d) >= 128 ||
            (d >= '0' && d <= '9') || (d >= 'a' && d <= 'z') || (d >= 'A' && d <= 'Z'))
            return "EUse CHANGE /old/new/";
        before = arg.substr(1,sep-1);
        after = arg.substr(sep+1,end-sep-1);
        flags = upper(trimLineArg(arg.substr(end+1)));
    }
    if (before.empty()) return "EEmpty search string";
    istringstream options(flags);
    flags.clear();
    for (string token; options >> token;) {
        if (token == "ALL") flags += '*';
        else if (token != "NX") flags += token;
    }
    if (flags.find_first_not_of("*ECFLS") != string::npos ||
        (flags.find('E') != string::npos && flags.find('C') != string::npos))
        return "EInvalid CHANGE options";
    bool exact = flags.find('E') != string::npos;
    bool every = flags.find('*') != string::npos;
    string needle = exact ? string(before) : upper(before);
    string result = "T";
    bool found = false;
    for (size_t i = 0; i < lines.size(); ++i) {
        auto body = lines[i].body;
        size_t recordStart = result.size();
        size_t start = 0;
        if (mask[i] == '+' && (every || (!found && i >= at))) {
            string folded;
            if (!exact) folded = upper(body);
            string_view hay = exact ? body : string_view(folded);
            do {
                auto p = lineMatch(hay,needle,flags,start);
                if (p == hay.npos) break;
                result += body.substr(start,p-start);
                result += after;
                found = true;
                start = p + needle.size();
            } while (every);
        }
        result += body.substr(start);
        result += lines[i].ending;
        // An emptied, unterminated final record ceases to exist.
        if (result.size() == recordStart) result[0] = 'D';
    }
    return found ? result : "ENo matches";
}

// The text hosts store UTF-8. A single-byte overwrite must preserve the
// length of the scalar, including the restrictions on its second byte.
bool validOverwrite(string_view line, size_t pos, unsigned char byte) {
    auto width = [](unsigned char ch) {
        return ch < 128 ? 1 : ch < 192 ? 0 : ch < 194 ? -1 :
               ch < 224 ? 2 : ch < 240 ? 3 : ch < 245 ? 4 : -1;
    };
    if (byte == 0 || byte == '\r' || byte == '\n' || width(byte) < 0 ||
        width(byte) != width(line[pos])) return false;
    if (byte < 128) return true;
    if (!pos && width(byte) == 0) return false;
    size_t lead = width(byte) == 0 ? pos-1 : pos;
    if (lead+1 >= line.size()) return false;
    unsigned char a = lead == pos ? byte : line[lead];
    unsigned char b = lead == pos ? line[lead+1] : byte;
    return !(a == 0xe0 && b < 0xa0) && !(a == 0xed && b >= 0xa0) &&
           !(a == 0xf0 && b < 0x90) && !(a == 0xf4 && b >= 0x90);
}

constexpr char hexDigits[] = "0123456789ABCDEF";

// One-based display coordinates. Each record occupies three rows.
string hexDigit(string_view text, int row, int column, char digit) {
    if (row <= 0 || (row-1)%3 == 0) return "ESelect a hex digit below the text";
    if (digit >= 'a' && digit <= 'f') digit -= 'a'-'A';
    auto nibble = string_view(hexDigits).find(digit);
    if (nibble == string_view::npos) return "EEnter a digit from 0 to F";
    auto lines = records(text);
    size_t index = (row-1)/3;
    if (index >= lines.size() || column < 1 || size_t(column) > lines[index].body.size())
        return "ESelect an existing byte";
    auto body = lines[index].body;
    size_t pos = column-1;
    unsigned char old = body[pos];
    unsigned char byte = row%3 == 2 ? (old & 15) | (nibble << 4) : (old & 240) | nibble;
    if (!validOverwrite(body,pos,byte)) return "EInvalid UTF-8, NUL or line break";
    string result = "T";
    result += text;
    result[1 + (body.data()-text.data()) + pos] = char(byte);
    return result;
}

string filterCommand(string_view request, string_view text, string_view prior, int row, int endRow, bool physical = false) {
    request = trimLineArg(request);
    auto split = request.find_first_of(" \t");
    auto op = upper(request.substr(0, split));
    auto arg = split == request.npos ? string_view() : trimLineArg(request.substr(split));
    auto option = upper(arg);
    if (op == "HEX") {
        if (option != "" && option != "ON" && option != "OFF") return "EUse HEX, HEX ON or HEX OFF";
        if (!prior.empty() && prior != "HEX") {
            if (option == "OFF") return "V" + string(prior);
            return "ERESET the line filter before HEX ON";
        }
        return option == "OFF" || (option.empty() && prior == "HEX") ? "R" : "VHEX";
    }
    if (prior == "HEX" && op != "RESET") return "EUse HEX OFF first";
    bool find = op == "F" || op == "FIND";
    bool exclude = op == "X" || op == "EXCLUDE";
    bool show = op == "SHOW";
    bool change = op == "C" || op == "CHANGE";
    bool remove = op == "DEL" || op == "DELETE";
    bool marked = op == "MARK" && (option == "DELETE" || option == "COPY") && !prior.empty();
    if (op == "RESET" || (op == "ALL" && arg.empty())) return "R";
    if (remove && arg.empty()) return {}; // ordinary editor delete
    if (!change && !find && !exclude && !show && !remove && !marked && op != "ALL") return {};

    bool every = false;
    if (find || exclude) {
        if (option.compare(0,4,"ALL ") == 0) {
            every = true;
            arg = trimLineArg(arg.substr(4));
        } else if (option.size() >= 4 && option.compare(option.size()-4,4," ALL") == 0) {
            every = true;
            arg = trimLineArg(arg.substr(0,arg.size()-4));
        }
        if (find && !every && prior.empty()) {
            if (arg.empty() || (arg.front() != '\'' && arg.front() != '"' && arg.front() != '/'))
                return {};
            if (arg.size() < 3 || arg.back() != arg.front()) return "EInvalid search delimiters";
            return "L" + string(arg.substr(1,arg.size()-2));
        }
    }
    auto lines = records(text);
    size_t n = lines.size();
    if (!n) return "EEmpty document";
    if (!prior.empty() && prior.size() != n) return "EDocument changed; reset the filter";
    string mask = prior.empty() ? string(n, '+') : string(prior);
    auto index = [&](int r) { return physical ? size_t(max(1,r)-1) : recordAt(mask,r); };
    size_t at = index(row);
    if (change) return changeLines(lines,mask,arg,at);
    if (remove || marked) {
        if (prior.empty()) return "ENo active line filter";
        string a,b,extra;
        istringstream words(option);
        words >> a >> b >> extra;
        if (remove && (a != "ALL" || (b != "X" && b != "NX") || !extra.empty()))
            return "EUse DEL ALL X or DEL ALL NX";
        bool copy = marked && option == "COPY";
        size_t last = index(endRow);
        string result = copy ? "C" : "D";
        bool any = false;
        for (size_t i = 0; i < n; ++i) {
            bool target = marked ? (i >= at && i <= last && mask[i] == '+')
                                 : mask[i] == (b == "X" ? '-' : '+');
            any |= target;
            if (target == copy) {
                result += lines[i].body;
                result += lines[i].ending;
            }
        }
        return any ? result : "ENo lines selected";
    }
    if (op == "ALL" && option == "~") {
        for (auto &ch : mask) ch = ch == '-' ? '+' : '-';
    } else if ((exclude || show) && (option == "ALL" || option == "*" || option.empty() ||
               option == "AREA" || option == "TOGGLE" || option.compare(0,5,"LINE ") == 0 ||
               option.find_first_not_of("0123456789") == string::npos)) {
        char value = show ? '+' : '-';
        size_t limit = n;
        if (option == "ALL") at = 0;
        if (at >= n) return "ELine outside file";
        if (option == "TOGGLE" || option.empty()) {
            limit = at+1;
            if (mask[at] == '-') {
                value = '+';
                while (limit < n && mask[limit] == '-') ++limit;
            }
        } else if (option == "AREA") {
            auto indent = lines[at].body.find_first_not_of(" \t");
            limit = at+1;
            while (limit < n && lines[limit].body.find_first_not_of(" \t") >= indent) ++limit;
        } else if (option != "ALL" && option != "*") {
            bool absolute = option.compare(0,5,"LINE ") == 0;
            istringstream number(absolute ? option.substr(5) : option);
            long long k;
            char tail;
            if (!(number >> k) || k <= 0 || (number >> tail) || (absolute && size_t(k) > n))
                return "EInvalid line number";
            if (absolute) at = size_t(k)-1;
            limit = absolute ? at+1 : at+min(n-at, size_t(k));
        }
        fill(mask.begin()+at, mask.begin()+limit, value);
    } else {
        if (arg.empty()) return "EEnter a search string";
        string flags;
        // Match the opening punctuation with its LAST occurrence. Quoted
        // spaces and intervening delimiters are literal, as in PIPE SELECT.
        unsigned char d = arg.front();
        if (d < 128 && !((d >= '0' && d <= '9') || (d >= 'A' && d <= 'Z') || (d >= 'a' && d <= 'z'))) {
            auto close = arg.rfind(char(d));
            if (!close) return "EMissing closing delimiter";
            flags = upper(trimLineArg(arg.substr(close+1)));
            arg = arg.substr(1, close-1);
        }
        if (arg.empty() || flags.find_first_not_of("+-ECFLSM") != string::npos ||
            (flags.find('+') != string::npos && flags.find('-') != string::npos) ||
            (flags.find('E') != string::npos && flags.find('C') != string::npos))
            return "EInvalid filter string or flags";
        bool exact = flags.find('E') != string::npos;
        bool subtract = exclude || flags.find('-') != string::npos;
        bool add = (find && !prior.empty()) || flags.find('+') != string::npos;
        bool within = flags.find('M') != string::npos;
        size_t last = index(endRow);
        auto needle = exact ? string(arg) : upper(arg);
        if (!subtract && !add) mask.assign(n, '-');
        bool single = find && !every;
        bool found = false;
        for (size_t j = 0; j < n; ++j) {
            size_t i = single ? (at+j)%n : j;
            if (within && (i < at || i > last)) continue;
            auto body = lines[i].body;
            if ((exact ? lineMatch(body,needle,flags) : lineMatch(upper(body),needle,flags)) == body.npos) continue;
            found = true;
            mask[i] = subtract ? '-' : '+';
            if (single) break;
        }
        if (!found) return "ENo matches";
    }
    return "V" + mask;
}
} // namespace

// Convert between UTF-8 byte positions and the editor's cursor units.
namespace {
int cursorUnits(string_view s, bool utf16) {
    int length = 0;
    for (unsigned char c : s)
        if ((c & 192) != 128) length += 1 + (utf16 && c >= 240);
    return length;
}

size_t paragraphColumns(string_view s) {
    size_t width = 0;
    for (unsigned char c : s) {
        if (c == '\t') width += 8-width%8;
        else if ((c & 192) != 128) ++width;
    }
    return width;
}

string paragraphEdit(string_view request, string_view text, int &point, bool utf16) {
    request = trimLineArg(request);
    bool toggle = upper(request) == "SPLITJ";
    auto op = upper(request.substr(0,2));
    if (!toggle && op != "TS" && op != "TF") return {};
    bool split = toggle || op == "TS";
    if (!toggle && request.size() > 2 && string_view(" \t0123456789").find(request[2]) == string_view::npos)
        return {}; // allow macro names beginning with TS or TF
    auto option = trimLineArg(request.substr(2));
    int number = split ? 1 : 80;
    if (!toggle && !option.empty()) {
        if (option.size() > 5 || option.find_first_not_of("0123456789") != option.npos)
            return "EExpected a numeric argument";
        number = stoi(string(option));
        if (split && number > 9999) return "EUse TS0 through TS9999";
        if (!split && !number) return "EUse a positive right margin";
    }

    auto lines = records(text);
    size_t i = 0;
    int start = 0;
    while (i < lines.size()) {
        int end = start + cursorUnits(lines[i].body,utf16);
        if (point <= end) break;
        start = end + int(lines[i].ending.size());
        ++i;
    }
    if (i == lines.size() || point < start) return "EPlace the cursor on a text line";
    auto body = lines[i].body;
    auto eol = lines[i].ending;
    if (eol.empty()) eol = i ? lines[i-1].ending : string_view("\n");
    size_t cut = 0;
    if (split) {
        int offset = start;
        while (cut < body.size() && offset < point) {
            unsigned char ch = body[cut++];
            offset += 1 + (utf16 && ch >= 240);
            while (cut < body.size() && (body[cut] & 192) == 128) ++cut;
        }
        if (offset != point) return "EInvalid cursor position";
    }
    if (toggle) {
        // The caret stays before the separator, so repeating SPLITJ
        // removes exactly the break we inserted, including both CRLF bytes.
        const size_t at = body.data()-text.data()+cut;
        string result = "T";
        result += text.substr(0,at);
        if (cut == body.size() && !lines[i].ending.empty())
            result += text.substr(at+eol.size());
        else {
            result += eol;
            result += text.substr(at);
        }
        return result;
    }
    auto first = body.find_first_not_of(" \t");
    if (first == body.npos) return "EPlace the cursor on a nonblank line";
    auto indent = body.substr(0,first);
    auto continuation = indent;
    if (i+1 < lines.size() && (i == 0 || trimLineArg(lines[i-1].body).empty())) {
        auto next = lines[i+1].body;
        auto n = next.find_first_not_of(" \t");
        if (n != next.npos) continuation = next.substr(0,n);
    }
    string result = "T";
    result += text.substr(0,body.data()-text.data());
    size_t last = i;
    if (split) {
        auto left = body.substr(0,cut);
        left = left.substr(0,left.find_last_not_of(" \t")+1);
        auto right = body.substr(cut);
        auto nonspace = right.find_first_not_of(" \t");
        if (nonspace != right.npos) right.remove_prefix(nonspace);
        else right = {};
        result += left;
        result += eol;
        result += continuation;
        point = cursorUnits(string_view(result).substr(1),utf16);
        for (int n = 0; n < number; ++n) {
            result += eol;
            if (n+1 == number) result += continuation;
        }
        result += right;
    } else {
        const size_t margin = size_t(number);
        const size_t base = paragraphColumns(continuation);
        size_t col = paragraphColumns(indent);
        if (margin <= max(base,col)) return "ERight margin is inside indentation";
        result += indent;
        point = start + cursorUnits(indent,utf16);
        bool hasWord = false;
        for (size_t j = i; j < lines.size(); ++j) {
            auto line = trimLineArg(lines[j].body);
            if (line.empty()) break;
            last = j;
            while (!line.empty()) {
                auto word = line.substr(0,line.find_first_of(" \t"));
                auto width = paragraphColumns(word);
                if (hasWord && col+1+width > margin) {
                    result += eol;
                    result += continuation;
                    col = base;
                } else if (hasWord) {
                    result += ' ';
                    ++col;
                }
                result += word;
                col += width;
                hasWord = true;
                line.remove_prefix(word.size());
                auto n = line.find_first_not_of(" \t");
                if (n == line.npos) break;
                line.remove_prefix(n);
            }
        }
    }
    auto tail = lines[last].body;
    result += text.substr(tail.data()-text.data()+tail.size());
    return result;
}
} // namespace

const char *text_flow(const char *request, const char *text, int *point, int utf16) {
    static thread_local string result;
    result = paragraphEdit(request,text,*point,utf16 != 0);
    return result.c_str();
}

const char *line_filter(const char *request, const char *text, const char *mask, int row, int last) {
    static thread_local string result;
    result = filterCommand(request,text,mask,row,last);
    return result.c_str();
}

const char *line_filter_macro(const char *request, const char *text, const char *mask, int row, int last) {
    static thread_local string result;
    result = filterCommand(request,text,mask,row,last,true);
    return result.c_str();
}

const char *hex_edit(const char *text, int row, int column, int digit) {
    static thread_local string result;
    result = hexDigit(text,row,column,digit >= 0 && digit < 128 ? char(digit) : 0);
    return result.c_str();
}

const char *line_preview(const char *text, const char *mask) {
    static thread_local string result;
    result.clear();
    auto lines = records(text);
    string_view visibility(mask);
    if (visibility == "HEX") {
        for (const auto &line : lines) {
            if (!result.empty()) result += '\n';
            for (unsigned char ch : line.body)
                result += ch < 32 || ch == 127 ? '.' : char(ch);
            for (int shift : {4,0}) {
                result += '\n';
                for (unsigned char ch : line.body) result += hexDigits[(ch >> shift) & 15];
            }
        }
        return result.c_str();
    }
    if (lines.size() != visibility.size()) return "";
    for (size_t i = 0; i < lines.size();) {
        if (i) result += '\n';
        if (mask[i] == '+') {
            result += lines[i++].body;
        } else {
            auto start = i++;
            while (i < lines.size() && mask[i] == '-') ++i;
            result += "---- " + to_string(i-start) + (i-start == 1 ? " line excluded" : " lines excluded") + " ----";
        }
    }
    return result.c_str();
}
