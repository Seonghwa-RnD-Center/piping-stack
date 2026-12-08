---
name: p-number
description: 사내 P-No API로 ASME BPVC Section IX Table QW/QB-422의 P-No.와 Group No.를 조회한다. BOM MATERIAL 문자열(A234-WPB, SA182-F11 CL.2 등)과 코드 에디션을 받아 에디션, 상태, P-No., Group No.를 보여준다. Use when the user asks for a P-No., P-Number, Group No., QW-422, or base metal grouping of a material.
allowed-tools: Bash(curl:*)
---

# P-No. 조회

P-No.와 Group No.는 P-No API의 응답에서만 가져온다. 기억이나 추측으로 채우지 않는다.

## API

- 기본 주소: `${WELD_PNO_API_URL:-http://2PMAI.seonghwa.co.kr:8010}` (사내 서버, IP `10.10.21.61`). 사내망에서만 열린다.
- 로컬에서 띄운 서버를 쓰려면 `WELD_PNO_API_URL=http://localhost:8010`으로 바꾼다.
- 자재가 여러 개면 POST 한 번으로 조회한다.

```bash
curl -sS -X POST "${WELD_PNO_API_URL:-http://2PMAI.seonghwa.co.kr:8010}/pno" \
  -H 'Content-Type: application/json' \
  -d '{"materials": ["A106-B", "A234-WPB"], "edition": "2021"}'
```

- 자재가 하나면 GET도 된다.

```bash
curl -sS -G "${WELD_PNO_API_URL:-http://2PMAI.seonghwa.co.kr:8010}/pno" \
  --data-urlencode "material=SA182-F11 CL.2" \
  --data-urlencode "edition=2021"
```

- 보유 에디션은 `GET /editions`로 확인한다.

## 절차

1. 사용자 요청에서 MATERIAL 문자열과 에디션을 뽑는다. 에디션을 말하지 않았으면 `edition`을 빼고 보낸다. 그러면 API가 최신 에디션을 쓰고 응답에 그 에디션을 적어 준다.
2. 위 curl로 조회한다.
3. 422 응답은 보유하지 않은 에디션이라는 뜻이다. `detail`을 그대로 보여 주고, 다른 에디션으로 바꿔 조회하지 않는다.
4. 연결이 안 되면 사내망에 연결되어 있는지, 사내 P-No API 서버가 켜져 있는지 확인하라고 알린다. 서버 설치·재시작 방법은 백엔드 저장소의 `pno-api/README.md`에 있다.

## 답변 형식

응답의 `edition`과 데이터 출처(`source.tag`, `source.commit_sha` 앞 7자리)를 먼저 적고, 자재마다 한 줄씩 표로 보여 준다.

| MATERIAL | 상태 | P-No. | Group No. | 근거 |
|---|---|---|---|---|
| `material` | `status` | `p_no` | `group_no` | `spec_raw` `grade_raw` (줄 `line`) |

- 근거 칸에는 후보 행의 `spec_raw`, `grade_raw`, `line`을 적는다.
- `group_no`가 `null`이면 "후보 간 불일치"라고 적는다. 빈칸으로 두지 않는다.
- `parts`가 둘 이상이면 part마다 한 줄씩 더 적는다.
- `AMBIGUOUS`, `NOT_FOUND`, `UNPARSED`인 자재는 "사람 검토 필요"라고 적는다. 후보 행이 있으면 규격, 등급, UNS, P-No., Group No., 제품 형태, 두께 범위를 함께 보여 준다.
- `DIRECT`는 BOM에 P-No.가 직접 적힌 경우다. 표 행 근거가 없다고 적는다.

## BOM 원문을 받은 경우

BOM 원문 문자열은 사내 BOM 변환 API의 `/convert`로 먼저 MATERIAL 필드를 얻을 수 있다. 이 스킬은 BOM 변환 API를 호출하지 않는다. 사용자가 변환한 MATERIAL 값을 주면 그 값으로 P-No API만 조회한다.
