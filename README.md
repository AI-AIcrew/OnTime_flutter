# OnTime_flutter

**OnTime - AI 기반 스마트 일정 관리 앱**

OnTime은 사용자의 일정을 관리하고, AI를 활용해 일정 정보를 분석하여 출발 시간을 계산하는 스마트 일정 관리 애플리케이션입니다.

## 주요 기능

- 일정 등록, 수정 및 삭제
- AI 자연어 기반 일정 정보 분석
- 현재 위치 기반 출발지 설정
- 주소 변환 및 위치 정보 처리
- 도보, 자전거 등 이동수단 선택
- 출발 시간 및 준비 시간 관리
- Firebase 기반 백엔드 연동
- 일정 알림 기능

## 기술 스택

- Flutter / Dart
- Firebase Cloud Functions
- Google Gemini API
- NAVER Maps API

## 프로젝트 실행

Flutter 패키지를 설치합니다.

```bash
flutter pub get
```

앱을 실행합니다.

```bash
flutter run
```

## Firebase Functions 실행

```bash
cd functions
npm install
```

Firebase 프로젝트의 환경변수와 API 키를 별도로 설정해야 합니다.

## 보안 안내

API 키, 비밀번호, `.secret.local`, `.env` 등의 민감한 설정 파일은 GitHub에 업로드하지 않습니다.

팀원은 필요한 API 키와 Firebase 설정을 별도로 구성해야 합니다.

## Repository

https://github.com/AI-AIcrew/OnTime_flutter
