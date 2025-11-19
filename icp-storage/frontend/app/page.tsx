'use client'

import { useState } from 'react'
import FileUpload from '@/components/FileUpload'
import FileList from '@/components/FileList'
import VideoPlayer from '@/components/VideoPlayer'

export default function Home() {
  const [selectedFileId, setSelectedFileId] = useState<number | null>(null)
  const [refreshTrigger, setRefreshTrigger] = useState(0)

  const handleUploadComplete = () => {
    setRefreshTrigger(prev => prev + 1)
  }

  const handleFileSelect = (fileId: number) => {
    setSelectedFileId(fileId)
  }

  return (
    <main className="container mx-auto px-4 py-8">
      <h1 className="text-4xl font-bold mb-8 text-center">
        ICP Video Storage & Streaming
      </h1>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
        {/* 左側: アップロードとファイルリスト */}
        <div className="space-y-8">
          <section className="bg-white rounded-lg shadow-md p-6">
            <h2 className="text-2xl font-semibold mb-4">動画アップロード</h2>
            <FileUpload onUploadComplete={handleUploadComplete} />
          </section>

          <section className="bg-white rounded-lg shadow-md p-6">
            <h2 className="text-2xl font-semibold mb-4">ファイル一覧</h2>
            <FileList
              refreshTrigger={refreshTrigger}
              onFileSelect={handleFileSelect}
              selectedFileId={selectedFileId}
            />
          </section>
        </div>

        {/* 右側: 動画プレイヤー */}
        <div>
          <section className="bg-white rounded-lg shadow-md p-6 sticky top-8">
            <h2 className="text-2xl font-semibold mb-4">動画再生</h2>
            {selectedFileId !== null ? (
              <VideoPlayer fileId={selectedFileId} />
            ) : (
              <div className="aspect-video bg-gray-200 rounded-lg flex items-center justify-center">
                <p className="text-gray-500">ファイルを選択してください</p>
              </div>
            )}
          </section>
        </div>
      </div>
    </main>
  )
}
