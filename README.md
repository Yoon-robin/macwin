<p align="center"><img src="Resources/icon.png" width="128" alt=""></p>

# macwin

맥에서 카운터 스트라이크 2를 하는 앱이에요. 윈도우용 스팀과 CS2를 맥에서 바로 돌려요. PC도, 스트리밍도 필요 없어요.

누를 단추는 늘 하나예요. **설치 → 스팀 로그인 → CS2 받기 → 플레이** 순서로 앱이 안내해요.

> [!WARNING]
> **경쟁전은 제재를 받을 수 있어요.** 이런 방식으로 맥에서 CS2를 하다가 VAC Live 경쟁전 제한을 두 번 받았다는 사람이 있어요([Sikarugir #301](https://github.com/Sikarugir-App/Sikarugir/issues/301)). 원인은 밝혀지지 않았고, Valve가 허용한다고 밝힌 적도 없어요. 아끼는 계정이라면 경쟁전은 윈도우 PC에서 하세요. 페이스잇은 맥에서 할 수 없어요.

## 필요한 것

- 애플 칩(M1 이후) 맥, macOS 15 이상
- 빈 공간 80GB. CS2가 약 72GB예요. 외장 디스크에 받아도 돼요.
- CS2가 있는 스팀 계정

## 설치

맥에서 터미널을 열고 한 줄씩 넣으세요. Xcode 명령어 도구가 없으면 첫 줄이 설치 창을 띄워요.

```sh
xcode-select --install
git clone https://github.com/Yoon-robin/macwin.git
cd macwin && Scripts/make-app.sh && cp -R dist/macwin.app /Applications/ && open /Applications/macwin.app
```

직접 만든 앱이라 "확인되지 않은 개발자" 경고가 뜨지 않아요. 남이 만든 `macwin.zip`을 받아서 열면 경고가 떠요. 그때는 **시스템 설정 → 개인정보 보호 및 보안 → 그래도 열기**를 누르세요.

앱을 켜고 **설치 시작**을 누르면 돼요. 인터넷 속도에 따라 5분에서 30분쯤 걸려요. 스팀은 처음에 스스로 업데이트하느라 멈춘 것처럼 보일 수 있어요.

## 잘 안 될 때

| 증상 | 해 볼 것 |
|---|---|
| 로그인 창이 안 보여요 | **스팀 창 보기**를 누르세요. 처음에는 창이 뜨기까지 몇 분 걸려요. |
| 스팀 창이 비었거나 멈췄어요 | **모두 끄기**를 누르고 **스팀 열기** |
| 스팀이 "연결 없음"이라고 해요 | 맥용 스팀을 끄세요. 두 스팀이 함께 켜져 있으면 생겨요. |
| 처음 몇 분 동안 끊겨요 | 셰이더를 만드는 중이에요. 봇전을 한 판 하면 줄어들어요. |
| 전체 화면으로 바꾸면 꺼져요 | 비디오 설정에서 **전체 창 모드**를 쓰세요. 모니터가 두 대일 때 생겨요. |
| 알림이 오면 마우스가 멈춰요 | 게임하는 동안 방해금지 모드를 켜세요. |
| 블루투스 마우스가 튀어요 | USB 동글로 연결하고 폴링 레이트를 500Hz로 낮추세요. |

그래도 안 되면 앱의 **기록 폴더**에서 가장 최근 파일을 보세요. 지울 때는 앱과 `~/Library/Application Support/macwin` 폴더를 지우면 돼요. CS2도 이 폴더 안에 있어요.

## 알아 둘 한계

- 엔진 파일(약 280MB)은 Highball이 GitHub에 올려 둔 것을 받아요. 그 파일이 사라지면 새로 설치할 수 없어요.
- 앱은 스스로 업데이트하지 않아요. 새 판은 위 설치 순서를 다시 하면 돼요.
- 통계나 사용 기록을 어디에도 보내지 않아요.

## Highball에서 바꾼 것

[gauthierpiarrette의 Highball](https://github.com/gauthierpiarrette/highball)(0.10.31 다음, 커밋 `ed0b0a0`)을 2026년 12월에 고쳐 만들었어요. 맥에서 윈도우 게임을 돌리는 어려운 일은 모두 Highball과 그 기여자들이 해냈어요.

- `Sources/HighballKit`: Highball의 엔진 모듈이에요. 저장 폴더 이름을 `macwin`으로 바꾼 것 말고는 그대로예요.
- `Sources/MacwinCore`: 새로 썼어요. CS2 환경 하나를 설치하고, 켜고, 끄고, 상태를 읽어요.
- `Sources/Macwin`: 새로 썼어요. 한국어 화면이에요.
- 뺐어요: Highball 앱 화면, 명령줄 도구, 자동 업데이트, 설치 통계, 디스코드 연동, 에픽·GOG·배틀넷 화면.
- `Resources/steam.json`은 [highball-db](https://github.com/gauthierpiarrette/highball-db)(CC0)의 스팀 설치 순서예요.

다른 게임도 하고 싶다면 원본 Highball을 쓰세요. 두 앱은 폴더가 달라서 함께 깔아도 부딪히지 않아요.

## 고치는 사람에게

```sh
swift test                      # 시험
Scripts/make-app.sh             # dist/macwin.app
Scripts/screenshots.sh shots light  # 단계마다 화면 찍기
```

Highball의 새 수정은 `git remote add upstream https://github.com/gauthierpiarrette/highball` 뒤에 `Sources/HighballKit`과 `spike/`만 받아 오세요.

## 라이선스

[GPL-3.0](LICENSE). Highball과 같아요. CS2, 스팀, VAC는 Valve의 상표이고 이 앱은 Valve와 관계가 없어요.
