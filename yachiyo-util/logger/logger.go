package logger

import (
	"fmt"
	"time"
)

type LogLevel int

const (
	Debug LogLevel = iota
	Info
)

var logLevel LogLevel = Info

const timeLayout = "2006.01.02 15:04:05"

func SetLogLevel(l LogLevel) {
	logLevel = l
}

type Logger struct {
	sourcename string
}

func New(sourcename string) *Logger {
	return &Logger{
		sourcename: sourcename,
	}
}

func (l *Logger) Success(format string, v ...any) {
	msg := fmt.Sprintf(format, v...)
	timeStr := time.Now().Format(timeLayout)
	fmt.Printf("\033[32m[%s] [SUCCESS] [%s] %s\033[0m\n", timeStr, l.sourcename, msg)
}

func (l *Logger) Info(format string, v ...any) {
	msg := fmt.Sprintf(format, v...)
	timeStr := time.Now().Format(timeLayout)
	fmt.Printf("\033[36m[%s] [INFO] [%s] %s\033[0m\n", timeStr, l.sourcename, msg)
}

func (l *Logger) Error(format string, v ...any) {
	msg := fmt.Sprintf(format, v...)
	timeStr := time.Now().Format(timeLayout)
	fmt.Printf("\033[31m[%s] [ERROR] [%s] %s\033[0m\n", timeStr, l.sourcename, msg)
}

func (l *Logger) Warn(format string, v ...any) {
	msg := fmt.Sprintf(format, v...)
	timeStr := time.Now().Format(timeLayout)
	fmt.Printf("\033[35m[%s] [WARN] [%s] %s\033[0m\n", timeStr, l.sourcename, msg)
}

func (l *Logger) DebugEnabled() bool {
	return logLevel == Debug
}

func (l *Logger) Debug(format string, v ...any) {
	if !l.DebugEnabled() {
		return
	}

	msg := fmt.Sprintf(format, v...)
	timeStr := time.Now().Format(timeLayout)
	fmt.Printf("\033[34m[%s] [DEBUG] [%s] %s\033[0m\n", timeStr, l.sourcename, msg)
}
