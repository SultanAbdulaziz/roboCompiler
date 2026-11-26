%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern FILE *yyin;
extern int lexicalError;
extern int yylineno;

typedef enum {
    RVAR,
    RCONST,
    RTASK
} Rtype;
typedef struct{
    char *name;
    Rtype rtype;
} Symbol;
Symbol *symbols = NULL;
int symbolCapacity = 0;

int symbolCount = 0;
int parsingError = 0;
int semanticError = 0;
int i;

int yylex();
void yyerror(const char *s);
void semantic_error(const char *s, const char *name, int line);
void addSymbol(char *name, Rtype rtype);
int  symbolLookup(const char *name, const Rtype rtype);
%}

%locations

%token 
ROBOT TASK BEGIN_KW END NUM TEXT CONST WHEN ORWHEN THEN OTHERWISE REPEAT TIMES 
MOVE TURN SAY SCAN DO PLUS MINUS MULT DIV MOD ASSIGN 
EQ NE LE LT GE GT LPAREN RPAREN SEMI COMMA DOT ID NUM_LITERAL TEXT_LITERAL

%type <String> ID
%type <String> TEXT_LITERAL
%type <Float> NUM_LITERAL

%union{
    char *String;
    float Float;
}

%%

Program:
    ROBOT ID SEMI tasks main_block
tasks:
    tasks task_def
    | %empty
task_def:
    TASK ID BEGIN_KW statements END SEMI
    {
        addSymbol($2, RTASK);
    }
main_block:
    BEGIN_KW statements END DOT
statements:
    statements statement
    | statement
statement:    
    simple_stmt SEMI
    | when_stmt
    | repeat_stmt
simple_stmt:
    decl
    | const_decl
    | assign_stmt
    | move_stmt
    | turn_stmt
    | say_stmt
    | scan_stmt
    | call_stmt
decl:
    type ID
    {
        addSymbol($2, RVAR);
    }
type:
    NUM
    | TEXT
const_decl:
    CONST ID ASSIGN literal
    { 
        addSymbol($2, RCONST);
    }
literal:
    NUM_LITERAL
    | TEXT_LITERAL
assign_stmt:
    ID ASSIGN expression
    {
        if(symbolLookup($1, RCONST) == 1)
            semantic_error("cannot modify constant", $1, @1.first_line);
    }
move_stmt:
    MOVE expression
turn_stmt:
    TURN expression
say_stmt:
    SAY expression_list
scan_stmt:
    SCAN ID
    {
        if(symbolLookup($2, RCONST) == 1)
            semantic_error("cannot modify constant", $2, @2.first_line);

    }
call_stmt:
    DO ID
    {
        if(symbolLookup($2, RTASK) == 0)
            semantic_error("call to undefined task", $2, @2.first_line);
    }
when_stmt: 
    WHEN expression THEN statements orwhen_stmt END
    | WHEN expression THEN statements orwhen_stmt OTHERWISE statements END
orwhen_stmt:
    %empty
    | ORWHEN expression THEN statements orwhen_stmt
repeat_stmt:
    REPEAT exp TIMES statements END
expression:
    exp EQ exp
    | exp NE exp
    | exp LT exp
    | exp LE exp
    | exp GT exp
    | exp GE exp
    | exp
exp:
    exp PLUS term
    | exp MINUS term
    | term
term:
    term MULT factor
    | term DIV factor
    | term MOD factor
    | factor
factor:
    LPAREN exp RPAREN
    | NUM_LITERAL
    | TEXT_LITERAL
    | ID
expression_list:
    expression_list COMMA expression
    | expression

%%

int main(int argc, char *argv[]){
    
    if(argc < 2)
        return 1;

    yyin = fopen(argv[1], "r");
    if(!yyin)
        return 1;

    yyparse();
    fclose(yyin);

    for(i = 0; i < symbolCount; i++)
        free(symbols[i].name);
    free(symbols);
    if(parsingError)
        return -1;

    if(lexicalError || semanticError)
        fprintf(stdout, "Parsing completed with errors.\n");
    else
        fprintf(stdout, "Parsing completed successfully: no errors.\n");

    return 0;

}

void yyerror(const char *s){
    fprintf(stdout, "Syntax error at line %d\n", yylineno);
    parsingError = 1;
}

void semantic_error(const char *s, const char *name, int line){
    fprintf(stdout, "Semantic error at line %d: %s '%s'\n", line, s, name);
    semanticError = 1;
}

void addSymbol(char *name, Rtype rtype){
    if(symbolCount == symbolCapacity){
        int capacity = symbolCapacity ? symbolCapacity * 2 : 256;
        Symbol *resized = realloc(symbols, capacity * sizeof(Symbol));
        if(!resized)
            exit(EXIT_FAILURE);
        symbols = resized;
        symbolCapacity = capacity;
    }

    Symbol sym = {name, rtype};
    symbols[symbolCount++] = sym;
}

int symbolLookup(const char *name, const Rtype rtype){
    for(i = 0; i<symbolCount; i++){
        if(strcmp(symbols[i].name, name) == 0 && symbols[i].rtype == rtype){
            return 1;
        }
    }
    return 0;
}