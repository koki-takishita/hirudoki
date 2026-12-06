# 一覧の1ページの件数。管理画面の表に合わせた数で、ほかの件数にする画面は、pagy を呼ぶ所で limit: を渡す
Pagy::OPTIONS[:limit] = 20
Pagy::OPTIONS.freeze
