enum ENUM_CSV_MODE {
    CSV_MODE_MEMORY,
    CSV_MODE_STREAM
};

//+------------------------------------------------------------------+
//| CSV Callback Interface                                           |
//+------------------------------------------------------------------+
class ICSVCallback {
  public:
    virtual void OnRow(int row, const string &cells[], int cols) = 0;
};

//+------------------------------------------------------------------+
//| CSV Row structure                                                |
//+------------------------------------------------------------------+
struct CSVRow {
    string cells[];
    ~CSVRow() {
        ArrayFree(cells);
    }
};

//+------------------------------------------------------------------+
//| CSV Handler class                                                |
//+------------------------------------------------------------------+
class CSVIO {
  private:
    string _Filename;
    ENUM_CSV_MODE _Mode;
    bool _HasHeaders;
    bool _IsCommonFile;
    int _Cols;
    int _Rows;

    // Memory mode variables
    string _Headers[];
    CSVRow _Data[];

    // Stream mode variables
    int _FileHandle;
    ulong _RowPositons[];

    // Helper methods
    int columnLettersToIndex(const string letters) {
        int result = 0;
        string upper = letters;
        StringToUpper(upper);
        for(int i = 0; i < StringLen(upper); i++) {
            char c = (char)StringGetCharacter(upper, i);
            if(c < 'A' || c > 'Z') return -1;
            result = result * 26 + (c - 'A' + 1);
        }
        return result - 1;
    }

    void parseExcelReference(const string ref, int &row, int &col) {
        string letters = "";
        string numbers = "";
        for(int i = 0; i < StringLen(ref); i++) {
            ushort c = StringGetCharacter(ref, i);
            if(c >= '0' && c <= '9') {
                numbers += ShortToString(c);
            } else {
                letters += ShortToString(c);
            }
        }
        col = columnLettersToIndex(letters);
        row = (int)StringToInteger(numbers) - 1 - (_HasHeaders ? 1 : 0);
    }

    bool loadMemoryMode() {
        ResetLastError();
        int m_handle = FileOpen(_Filename, FILE_READ|FILE_ANSI|FILE_CSV|(_IsCommonFile ? FILE_COMMON : FILE_CSV),'\n');
        if(m_handle == INVALID_HANDLE) return false;

        // Read headers
        if(_HasHeaders && !FileIsEnding(m_handle)) {
            string header_line = FileReadString(m_handle);
            StringSplit(header_line, ',', _Headers);
            _Cols = ArraySize(_Headers);
        }

        // Read data
        int row = 0;
        while(!FileIsEnding(m_handle)) {
            string line = FileReadString(m_handle);
            string columns[];
            int count = StringSplit(line, ',', columns);
            if(count > _Cols) _Cols = count;


            if(ArraySize(_Data) <= row) {
                ArrayResize(_Data, ArraySize(_Data) + 7000);
            }

            ArrayResize(_Data[row].cells, _Cols);

            for(int i = 0; i < _Cols; i++) {
                if(i < count) _Data[row].cells[i] = columns[i];
                else _Data[row].cells[i] = "";
            }
            row++;
            ArrayFree(columns);
        }
        _Rows = row;
        ArrayResize(_Data, row);
        FileClose(m_handle);
        return true;
    }

    bool loadStrea_Mode() {
        ResetLastError();
        int m_handle = FileOpen(_Filename, FILE_READ|FILE_ANSI|FILE_CSV|(_IsCommonFile ? FILE_COMMON : FILE_CSV), '\n');
        if(m_handle == INVALID_HANDLE) return false;

        // Build row index
        _Rows = 0;
        _Cols = 0;
        ArrayResize(_RowPositons, 0);

        if(_HasHeaders) {
            FileReadString(m_handle); // Skip headers
        }

        while(!FileIsEnding(m_handle)) {
            ulong pos = FileTell(m_handle);
            if(ArraySize(_RowPositons) <= _Rows) {
                ArrayResize(_RowPositons, ArraySize(_RowPositons) + 7000);
            }

            _RowPositons[_Rows] = pos;

            string line = FileReadString(m_handle);
            string columns[];
            int count = StringSplit(line, ',', columns);
            if(count > _Cols) _Cols = count;

            _Rows++;
        }
        ArrayResize(_RowPositons, _Rows);
        FileClose(m_handle);
        return true;
    }

  public:
    CSVIO(string filename, bool has_headers = false,bool isCommon = true, ENUM_CSV_MODE mode = CSV_MODE_MEMORY) {
        _Filename = filename;
        _HasHeaders = has_headers;
        _Mode = mode;
        _Cols = 0;
        _Rows = 0;
        _FileHandle = INVALID_HANDLE;
        _IsCommonFile = isCommon;
    }

    ~CSVIO() {
        if(_FileHandle != INVALID_HANDLE) FileClose(_FileHandle);
        ArrayFree(_Headers);
        ArrayFree(_Data);

        ArrayFree(_RowPositons);
    }

    bool load() {
        if(_Mode == CSV_MODE_MEMORY) {
            return loadMemoryMode();
        } else {
            return loadStrea_Mode();
        }
    }

    int getRowsCount() const {
        return _Rows;
    }

    int getColsCount() const {
        return _Cols;
    }

    string getCell(int row, int col) {
        if(row < 0 || row >= _Rows || col < 0 || col >= _Cols) return "";

        if(_Mode == CSV_MODE_MEMORY) {
            return _Data[row].cells[col];
        } else {
            if(_FileHandle == INVALID_HANDLE) {
                _FileHandle = FileOpen(_Filename, FILE_READ|FILE_ANSI|(_IsCommonFile ? FILE_COMMON : FILE_CSV)|FILE_CSV, '\n');
                if(_FileHandle == INVALID_HANDLE) return "";
            }

            if(FileSeek(_FileHandle, _RowPositons[row], SEEK_SET)) {
                string line = FileReadString(_FileHandle);
                string columns[];
                int count = StringSplit(line, ',', columns);
                if(col < count) return columns[col];
            }
            return "";
        }
    }

    string getCellRange(int row, int col,int rowE,int colE) {
        if(row < 0 || row >= _Rows || col < 0 || col >= _Cols) return "";
        if(rowE < 0 || rowE >= _Rows || colE < 0 || colE >= _Cols) return "";

        if(_Mode == CSV_MODE_MEMORY) {
            string output = "";
            for(int i = row; i <= rowE ; i++) {
                for(int j = col ; j <= colE; j++) {
                    output += _Data[i].cells[j];
                    if(j < colE)
                        output += ",";
                }
                if(i < rowE)
                    output += "\n";
            }
            return output;
        } else {
            if(_FileHandle == INVALID_HANDLE) {
                _FileHandle = FileOpen(_Filename, FILE_READ|FILE_ANSI|(_IsCommonFile ? FILE_COMMON : FILE_CSV)|FILE_CSV, '\n');
                if(_FileHandle == INVALID_HANDLE) return "";
            }

            string output = "";

            for(int i = row; i <= rowE ; i++) {
                if(FileSeek(_FileHandle, _RowPositons[i], SEEK_SET)) {
                    string line = FileReadString(_FileHandle);
                    string columns[];
                    int count = StringSplit(line, ',', columns);
                    for(int j = col; j <= colE ; j++) {
                        output += columns[j];
                        if(j < colE)
                            output += ",";
                    }

                    ArrayFree(columns);
                }
                if(i < rowE)
                    output += "\n";
            }

            return output;
        }
    }

    string getCell(string excel_ref) {
        int row, col;
        int rowE,colE;
        string parts[];
        StringSplit(excel_ref,':',parts);
        parseExcelReference(parts[0], row, col);
        if(ArraySize(parts) > 1) {
            parseExcelReference(parts[1], rowE, colE);
            return getCellRange(row, col,rowE,colE);
        }
        return getCell(row, col);
    }

    // Stream mode iteration
    bool seekToRow(int row) {
        if(_Mode != CSV_MODE_STREAM) return false;
        if(row < 0 || row >= _Rows) return false;

        if(_FileHandle == INVALID_HANDLE) {
            _FileHandle = FileOpen(_Filename, FILE_READ|FILE_ANSI|(_IsCommonFile ? FILE_COMMON : FILE_CSV)|FILE_CSV, '\n');
            if(_FileHandle == INVALID_HANDLE) return false;
        }
        return FileSeek(_FileHandle, _RowPositons[row], SEEK_SET);
    }

    string readNextRow() {
        if(_Mode != CSV_MODE_STREAM) return "";
        if(FileIsEnding(_FileHandle)) return "";
        return FileReadString(_FileHandle);
    }

    //+------------------------------------------------------------------+
    //| Iterate through rows with callback                               |
    //+------------------------------------------------------------------+
    void forEach(int start, int end, ICSVCallback* callback) {
        if(!callback) return;
        if(start < 0) start = 0;
        int actualEnd = (end == -1) ? (_Rows - 1) : MathMin(end, _Rows - 1);
        if(actualEnd < start) return;

        if(_Mode == CSV_MODE_MEMORY) {
            for(int i = start; i <= actualEnd; i++) {
                if(i >= ArraySize(_Data)) break;
                callback.OnRow(i, _Data[i].cells, _Cols);
            }
        } else {
            int originalHandle = _FileHandle;
            ulong originalPos = 0;
            bool needClose = false;

            if(_FileHandle == INVALID_HANDLE) {
                _FileHandle = FileOpen(_Filename, FILE_READ|FILE_ANSI|(_IsCommonFile ? FILE_COMMON : FILE_CSV)|FILE_CSV, '\n');
                if(_FileHandle == INVALID_HANDLE) return;
                needClose = true;
            } else {
                originalPos = FileTell(_FileHandle);
            }

            for(int i = start; i <= actualEnd; i++) {
                if(i >= _Rows) break;
                if(FileSeek(_FileHandle, _RowPositons[i], SEEK_SET)) {
                    string line = FileReadString(_FileHandle);
                    string columns[];
                    int count = StringSplit(line, ',', columns);

                    // Pad with empty strings to match column count
                    ArrayResize(columns, _Cols);
                    for(int j = count; j < _Cols; j++) columns[j] = "";

                    callback.OnRow(i, columns, _Cols);
                }
            }


            FileSeek(_FileHandle, originalPos, SEEK_SET);

        }
    }
};